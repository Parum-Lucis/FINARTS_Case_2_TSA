# Estimation tools for the report: parallel model fitting and a cache of the slow results.
#
# The report spends most of its knit time in Section 5 (about 300 GARCH fits and large Monte Carlo runs). Two things
# keep that cost down without changing any number:
#
#   * est_parallel() runs independent model fits on several R processes. Every fit is deterministic given its data,
#     specification and solver, so it returns exactly what the same fit returns in sequence.
#   * cached() stores the result of a slow block in data/processed/cache/ and reuses it while the block's code and
#     inputs are unchanged. Estimation and reporting are thereby separate: the first knit estimates, later knits
#     (in any output format) only build text, tables and figures from the stored results.
#
# Controls, set as environment variables before knitting:
#   REPORT_CACHE    "use" (default): reuse stored results when valid; "refresh": re-estimate and overwrite them;
#                   "off": neither read nor write the cache.
#   REPORT_WORKERS  number of parallel R processes; 1 runs everything in sequence. Default: the available cores
#                   minus one (one core is left for the knitting session and the rest of the machine).
# For example, in PowerShell:  $env:REPORT_CACHE = "refresh"; $env:REPORT_WORKERS = "4"
#
# A stored result is valid only if a hash of everything it depends on is unchanged: the code of the block, the data
# and settings listed in est_data_names, the code of the helper functions listed in est_function_names, the fitted
# GARCH models once they exist, and the R and rugarch versions. A block that uses another input must name it in
# the `deps` argument of cached().

est_mode <- function() {
  mode <- tolower(Sys.getenv("REPORT_CACHE", "use"))
  if (!mode %in% c("use", "refresh", "off")) stop("REPORT_CACHE must be use, refresh or off, not ", mode)
  mode
}

est_workers <- function() {
  w <- suppressWarnings(as.integer(Sys.getenv("REPORT_WORKERS", NA)))
  if (is.na(w)) w <- max(parallelly::availableCores() - 1L, 1L)
  max(w, 1L)
}

est_cache_dir <- function() {
  dir <- here::here("data", "processed", "cache")
  if (!dir.exists(dir)) dir.create(dir, recursive = TRUE)
  dir
}

# ---- Worker functions -----------------------------------------------------------------------------------------
# These run on the parallel workers, so they must not refer to anything in the knitting session. They are created
# in their own environment, which travels with them when they are sent to a worker; rugarch is attached there by
# est_parallel().
est_env <- new.env(parent = globalenv())

# Forecast path of the conditional standard deviation, h days ahead, from a fitted rugarch model. For the component
# model rugarch's forecasts beyond the first day start from the wrong long-run component (rugarch 1.5-6), so the
# path comes from the model's own recursion, checked against rugarch's one-day forecast.
est_env$est_sigma_path <- function(fit, h) {
  from_rugarch <- as.numeric(sigma(ugarchforecast(fit, n.ahead = h)))
  if (fit@model$modeldesc$vmodel != "csGARCH") return(from_rugarch)
  cf <- coef(fit)
  qT <- tail(fit@fit$q, 1); s2T <- tail(as.numeric(sigma(fit)), 1)^2; e2T <- tail(fit@fit$residuals, 1)^2
  q <- s2 <- numeric(h)
  q[1]  <- cf[["omega"]] + cf[["eta11"]] * qT + cf[["eta21"]] * (e2T - s2T)
  s2[1] <- q[1] + cf[["alpha1"]] * (e2T - qT) + cf[["beta1"]] * (s2T - qT)
  for (i in seq_len(h)[-1]) {
    q[i]  <- cf[["omega"]] + cf[["eta11"]] * q[i - 1]
    s2[i] <- q[i] + (cf[["alpha1"]] + cf[["beta1"]]) * (s2[i - 1] - q[i - 1])
  }
  stopifnot("The component-model recursion no longer reproduces rugarch's one-day forecast" =
              abs(sqrt(s2[1]) - from_rugarch[1]) < 1e-6)
  sqrt(s2)
}

# One GARCH(1,1) fit: the specification Section 5 uses (variance model, ARMA mean, error distribution), estimated
# by maximum likelihood with rugarch's hybrid solver. With catch = TRUE a failed fit returns NULL.
est_env$est_fit_garch <- function(vmodel, dist, p, q, include_mean, x, catch = TRUE) {
  spec <- ugarchspec(variance.model = list(model = vmodel, garchOrder = c(1, 1)),
                     mean.model = list(armaOrder = c(p, q), include.mean = include_mean),
                     distribution.model = dist)
  if (catch) tryCatch(ugarchfit(spec, x, solver = "hybrid"), error = function(e) NULL)
  else ugarchfit(spec, x, solver = "hybrid")
}

# One monthly re-estimation: fit on the first n_est returns, hold the parameters fixed, filter the returns up to the
# end of the month (rows idx), and take the 30-day forecast path from the fit. Returns only what the evaluation uses.
est_env$est_roll_one <- function(vmodel, dist, p, q, include_mean, ret, n_est, idx, h) {
  f <- est_fit_garch(vmodel, dist, p, q, include_mean, ret[seq_len(n_est)])
  if (is.null(f) || convergence(f) != 0) return(list(converged = FALSE))
  fixed_spec <- getspec(f); setfixed(fixed_spec) <- as.list(coef(f))
  flt <- ugarchfilter(fixed_spec, ret[seq_len(max(idx))], n.old = n_est)
  cf <- coef(f)
  list(converged = TRUE,
       mu = as.numeric(fitted(flt))[idx], sigma = as.numeric(sigma(flt))[idx],
       skew = if ("skew" %in% names(cf)) cf[["skew"]] else 1,
       shape = if ("shape" %in% names(cf)) cf[["shape"]] else 5,
       path30 = est_sigma_path(f, h))
}

for (nm in ls(est_env)) environment(est_env[[nm]]) <- est_env
est_sigma_path <- est_env$est_sigma_path
est_fit_garch  <- est_env$est_fit_garch
est_roll_one   <- est_env$est_roll_one

# ---- Parallel runner -------------------------------------------------------------------------------------------
# Like purrr::pmap(.l, .f), spread over REPORT_WORKERS R processes, one task per future so that slow fits do not
# hold up the rest. The results come back in the order of the tasks. If the workers cannot be started, or a task
# fails on one, the whole run is repeated in sequence, which reports the error in the usual way.
est_parallel <- function(.l, .f) {
  n <- length(.l[[1]])
  workers <- min(est_workers(), n)
  if (workers <= 1L) return(purrr::pmap(.l, .f))
  old_plan <- future::plan(future::multisession, workers = workers)
  on.exit(future::plan(old_plan), add = TRUE)
  tryCatch(
    furrr::future_pmap(.l, .f, .options = furrr::furrr_options(seed = NULL, packages = "rugarch", scheduling = Inf)),
    error = function(e) {
      message("Parallel run failed (", conditionMessage(e), "); repeating in sequence")
      purrr::pmap(.l, .f)
    }
  )
}

# ---- Cache -----------------------------------------------------------------------------------------------------
est_data_names <- c("returns", "selected_order", "arima_mean", "garch_models", "garch_selected", "data_versions",
                    "oos_start", "split_date", "halves", "forecast_horizon", "ann_days", "shape_lower_bound",
                    "n_paths", "n_param_draws")
est_function_names <- c("est_fit_garch", "est_roll_one", "est_sigma_path", "ret_of", "annualise", "garch_sigma_path",
                        "cs_path", "cs_simulate", "draw_parameters", "lag1_abs_cor", "realised_vol", "pct3")

est_dep <- function(x) if (is.function(x)) paste(deparse(x), collapse = "\n") else x

# Everything a stored result may depend on that is not written in the block itself.
est_state <- function() {
  env <- globalenv()
  data <- mget(est_data_names, envir = env, ifnotfound = rep(list(NULL), length(est_data_names)))
  funs <- lapply(mget(est_function_names, envir = env, ifnotfound = rep(list(NULL), length(est_function_names))), est_dep)
  fits <- get0("garch_fits", envir = env)
  fit_state <- if (is.null(fits)) NULL else lapply(fits, function(f) list(coef(f), rugarch::likelihood(f)))
  list(data = data, functions = funs, fits = fit_state,
       versions = c(R = as.character(getRversion()), rugarch = as.character(utils::packageVersion("rugarch"))))
}

# cached("name", { slow code }, deps = list(extra inputs)) evaluates the code once and stores the value in
# data/processed/cache/name.rds with a hash of the code and its dependencies. While the hash is unchanged the stored
# value is returned and the code is not run. Code inside the block that draws random numbers must set its own seed,
# as the blocks in Section 5 do, so that what follows does not depend on whether the block ran.
cached <- function(name, expr, deps = list()) {
  mode <- est_mode()
  if (mode == "off") return(expr)
  code <- paste(deparse(substitute(expr)), collapse = "\n")
  key  <- rlang::hash(list(code = code, state = est_state(), deps = lapply(deps, est_dep)))
  file <- file.path(est_cache_dir(), paste0(name, ".rds"))
  if (mode == "use" && file.exists(file)) {
    stored <- tryCatch(readRDS(file), error = function(e) NULL)
    if (!is.null(stored) && identical(stored$key, key)) {
      message("Cache: reusing ", name)
      return(stored$value)
    }
  }
  start <- Sys.time()
  value <- expr
  message(sprintf("Cache: estimated %s in %.0f s", name, as.numeric(difftime(Sys.time(), start, units = "secs"))))
  saveRDS(list(key = key, value = value), file)
  value
}

# ---- Checking that two runs agree ------------------------------------------------------------------------------
# After knitting in this R session (the report is rendered in the global environment), est_snapshot("a.rds") saves
# the estimation results of Section 5. Knit again under other settings (for example REPORT_WORKERS=1 with
# REPORT_CACHE=off against the default) and est_compare("a.rds", "b.rds") reports whether every result agrees.
est_snapshot <- function(file) {
  env <- globalenv()
  fit_summary <- function(df) {
    if (is.null(df)) return(NULL)
    lapply(df$fit, function(f) list(coef = coef(f), loglik = rugarch::likelihood(f), convergence = rugarch::convergence(f)))
  }
  snap <- list(
    garch_all = fit_summary(get0("garch_all", envir = env)),
    mean_tests = fit_summary(get0("mean_tests", envir = env)),
    garch_versions = fit_summary(get0("garch_versions", envir = env)),
    garch_halves = get0("garch_halves", envir = env),
    garch_roll = get0("garch_roll", envir = env),
    garch_sim = get0("garch_sim", envir = env),
    sim_check = get0("sim_check", envir = env),
    param_uncertainty = get0("param_uncertainty", envir = env))
  saveRDS(snap, file)
  invisible(snap)
}

est_compare <- function(file_a, file_b, tolerance = 0) {
  a <- readRDS(file_a); b <- readRDS(file_b)
  res <- vapply(names(a), function(n) isTRUE(all.equal(a[[n]], b[[n]], tolerance = tolerance)), logical(1))
  print(res)
  invisible(all(res))
}
