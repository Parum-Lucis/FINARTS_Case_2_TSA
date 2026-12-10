![Can They Hold Their Liquor? Group 6, FINARTS Case Study 2, with a bottle that is half Ginebra San Miguel gin and half Emperador brandy](%5BFINARTS%5D%20Case%20Study%202.png)

# Can They Hold Their Liquor?

**Forecasting 30-Trading-Day Volatility for Emperador and Ginebra San Miguel Returns with ARIMA–GARCH Models, 2016–2025**

FINARTS C02 · Group 6: Adrian Denzel Macayan, Lara Stephanie Miranda, Tiarra Olaco, Marco Antonio Roa

## Summary

This report examines how the returns of Emperador Inc. (EMI) and Ginebra San Miguel Inc. (GSMI) behave, and forecasts their volatility over the next 30 trading days, using daily log returns from 2016 to 2025.

| Question | Finding |
|---|---|
| Can returns be predicted? | Only barely. ARIMA(1,0,0) models show EMI's returns tend to continue and GSMI's to reverse, but neither significantly beat a no-change forecast in 2025, and the predictable part is too small to cover trading costs. |
| How does volatility behave? | It clusters, and extreme moves are common. A component GARCH model with normal inverse Gaussian errors (csGARCH-NIG) was selected for both companies. |
| What is the 30-day forecast? | Annualized volatility of 19.4% for EMI and 19.2% for GSMI. Realized volatility in early 2026 was 16.4% and 9.3%, both within the simulated ranges. |
| What does it mean for risk? | The two shares are barely correlated, so holding both can lower risk. Risk management should rely on changing volatility and tail-risk measures, not on predicting price direction. |

## Deliverables

> **The PDF is the canonical submission.** The HTML and Word versions are provided to meet the submission requirements. They are formatted to match the PDF as closely as each format allows, but they are not exact copies. Where either one differs from the PDF, follow the PDF.

| File | What it is |
|---|---|
| [`Case_Study_Report.pdf`](Case_Study_Report.pdf) | **The report (canonical)** |
| [`Case_Study_Report.html`](Case_Study_Report.html) | Web version, formatted to match the PDF. Download it and open it in a browser. |
| [`Case_Study_Report.docx`](Case_Study_Report.docx) | Word version, formatted to match the PDF |
| [`report/`](report) | R Markdown source |
| [`data/`](data) | Raw price data and processed returns, described under [Data](#data) |

The `output/` folder holds the copies written each time the report is knitted.

### How the HTML and Word versions follow the PDF

All three are built from the same R Markdown source, so their text, tables and figures come from the same code. The formatting is matched like this:

| | PDF (canonical) | HTML | Word |
|---|---|---|---|
| Typeface | Latin Modern | Latin Modern, built into the file | Century Schoolbook, a close match that comes with Microsoft Office |
| Body text | 10 pt, justified | Justified, sized for the screen | 10 pt, justified |
| Cover | Own page | Centered at the top of the web page | Own page |
| Tables | Ruled top, bottom and under the header | Same rules | Same rules |
| Set up in | `cover.tex` | `report-style.css`, `fonts/` | `word-reference.docx` |

What still differs:

- **HTML** is one continuous web page, so it has no page numbers.
- **Word** breaks pages in different places, numbers them differently and puts the widest tables on landscape pages. On a computer without Century Schoolbook, it uses a substitute typeface.

## Data

All prices are for shares listed on the Philippine Stock Exchange (PSE), in Philippine pesos (PHP).

### Raw files (`data/raw`)

Exports of daily price history from LSEG Workspace, one Excel file per company: the main files downloaded on 28 November 2026, the holdout files on 7 December 2026. The report reads them as exported; they are not edited by hand.

| File | Company | Instrument code | Window | Notes |
|---|---|---|---|---|
| `EMI_Dec2015_Dec2025.xlsx` | Emperador Inc. | EMI.PS | 1 Dec 2015 to 31 Dec 2025 | Daily, PHP. |
| `GSMI_Dec2015_Dec2025.xlsx` | Ginebra San Miguel Inc. | GSMI.PS | 15 Dec 2015 to 31 Dec 2025 | Daily, PHP. Prices adjusted backwards for special cash dividends (Section 2 of the report). |
| `EMI_Dec2025_Mar2026.xlsx` | Emperador Inc. | EMI.PS | 1 Dec 2025 to 31 Mar 2026 | Daily, PHP. Holdout period: only the first 30 trading days of 2026 are used, to check the volatility forecast. |
| `GSMI_Dec2025_Mar2026.xlsx` | Ginebra San Miguel Inc. | GSMI.PS | 1 Dec 2025 to 31 Mar 2026 | Daily, PHP. Holdout period, as for EMI. Prices on the same adjusted basis as the main file (their December 2025 returns match it). |

Each export has a block of summary statistics at the top; the price table starts at the row whose first cell is `Exchange Date`. In the main files its columns are Exchange Date (Excel day number), Close, Net, %Chg, Open, Low, High, Volume, Turnover - PHP and Flow; the holdout files have only Exchange Date, Close, Open, Low, High and Volume. The report finds each column by its header.

### Processed files (`data/processed`)

Exported from an earlier run of the report. The report itself reads only the raw files, so knitting does not rewrite these. Rows on dates without trading (market closures, rows copied over closures, and Ginebra's days without a trade) are removed, as described in Section 2.

`prices_daily.csv`: one row per company and trading day, 1 December 2015 (EMI) or 16 December 2015 (GSMI) to 29 December 2025.

| Column | Meaning |
|---|---|
| `ticker` | EMI or GSMI |
| `date` | Exchange date (YYYY-MM-DD) |
| `close_php` | Closing price, PHP per share (GSMI adjusted for special cash dividends, as exported) |
| `volume_shares` | Shares traded that day |
| `value_traded_php` | Peso value traded that day |

`returns_daily.csv`: one row per company and trading day, 4 January 2016 to 29 December 2025 (the estimation sample).

| Column | Meaning |
|---|---|
| `ticker` | EMI or GSMI |
| `date` | Exchange date of the return |
| `previous_date` | Date of the previous close used |
| `log_return_pct` | 100 × (ln close on `date` − ln close on `previous_date`) |
| `trading_days_covered` | PSE trading days the return spans (more than 1 after a day without a trade) |

`holdout_returns_2026.csv`: same columns as `returns_daily.csv`, for the first 30 PSE trading days of 2026 (2 January to 12 February 2026). Not used to estimate any model.

### Cache (`data/processed/cache`)

Written by `report/estimation_tools.R` when the report is knitted: the results of the slow model-estimation steps in Section 5 (the GARCH fits, the monthly re-estimations of 2025 and the Monte Carlo runs), one `.rds` file each. A stored result is reused only while the code and the data it depends on are unchanged, so the first knit estimates and later knits only build the text, tables and figures. The folder can be deleted at any time; the next knit recreates it. It is not tracked by git. `REPORT_CACHE=refresh` forces a new estimate and `REPORT_WORKERS=1` runs the fits one after another instead of in parallel.

## How to read the source

Start with [`report/Case_Study_Report.Rmd`](report/Case_Study_Report.Rmd). It holds the title, the output settings, the shared setup code and the executive summary, then pulls in one file per section, in this order:

| Section | File in `report/sections/` | Covers |
|---|---|---|
| 1. Introduction | `section_01_introduction.Rmd` | Rationale, literature, framework, research questions and hypotheses |
| 2. Data | `section_02_data.Rmd` | Data source, cleaning and price history |
| 3. Exploratory Data Analysis | `section_03_exploratory_data_analysis.Rmd` | Descriptive statistics, volatility patterns, stationarity tests |
| 4. ARIMA | `section_04_arima.Rmd` | Model selection, diagnostics, return forecasts |
| 5. GARCH | `section_05_garch.Rmd` | Volatility models, 30-day forecast, robustness checks |
| 6. Comparative Analysis | `section_06_comparative_analysis.Rmd` | EMI against GSMI, shared industry context |
| 7. Financial Conclusion | `section_07_financial_conclusion.Rmd` | Insights for stakeholders, hypotheses, limitations, conclusion |

Inside a section file you will see:

- **Code chunks**, between ```` ```{r} ```` and ```` ``` ````, which load data, estimate models and draw the tables and figures.
- **Inline code**, such as `` `r ...` ``, which fills a computed number into a sentence, so the text follows the results.
- **`stopifnot(...)` checks**, which stop the knit if the results no longer support what the text says.
- **Tokens** such as `{{tbl:next}}` and `{{fig:next}}`, which become table and figure numbers when the report is built.

Supporting files in `report/`:

| File | Purpose |
|---|---|
| `estimation_tools.R` | Runs the slow model estimates in parallel and caches them |
| `Case-2-Bibliography.bib`, `apa.csl` | References and APA citation style |
| `cover.tex` | PDF cover page |
| `report-style.css`, `fonts/` | Format the HTML file to match the PDF |
| `word-reference.docx` | Formats the Word file to match the PDF |
| `report-layout.lua`, `report-xref.lua` | Layout of the HTML and Word files, and table and figure numbering |

## How to rebuild the report

1. Open `FINARTS_Case_2_TSA.Rproj` in RStudio.
2. Open `report/Case_Study_Report.Rmd`.
3. Click **Knit**. The PDF, HTML and Word files are written to `output/`, with the formatting described above.
4. To update the copies at the top of the repository, copy the new files from `output/` over them.

The PDF needs a LaTeX installation, such as TinyTeX. Missing R packages are installed automatically. The first knit takes a few minutes while the models are estimated; later knits reuse the cached results. Close any open copy of the output files before knitting.
