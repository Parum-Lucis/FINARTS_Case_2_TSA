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

> **The PDF is the canonical submission.** The Word files are conversions provided to comply with the submission requirements, and they may have formatting issues, such as shifted page breaks, resized tables or misplaced figures. Where a Word file differs from the PDF, follow the PDF.

| File | What it is |
|---|---|
| [`Case_Study_Report_final.pdf`](Case_Study_Report_final.pdf) | **The report (canonical)** |
| [`Case_Study_Report_final.html`](Case_Study_Report_final.html) | The report as a web page. Download it and open it in a browser. |
| [`Case_Study_Report_word_converted.docx`](Case_Study_Report_word_converted.docx) | Word version, converted from the PDF |
| [`Case_Study_Report_ilovepdf_conversion.docx`](Case_Study_Report_ilovepdf_conversion.docx) | Word version, converted from the PDF with iLovePDF |
| [`Case_Study_Report_knitted.docx`](Case_Study_Report_knitted.docx) | Word version, built directly from the R Markdown source |
| [`report/`](report) | R Markdown source |
| [`data/`](data) | Raw price data and processed returns |

The `output/` folder holds the copies written each time the report is knitted.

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
| `word-reference.docx` | Styles for the knitted Word file |
| `report-layout.lua`, `report-xref.lua` | Layout of the HTML and Word files, and table and figure numbering |

## How to rebuild the report

1. Open `FINARTS_Case_2_TSA.Rproj` in RStudio.
2. Open `report/Case_Study_Report.Rmd`.
3. Click **Knit**. The PDF, HTML and Word files are written to `output/`.

The PDF needs a LaTeX installation, such as TinyTeX. Missing R packages are installed automatically. The first knit takes a few minutes while the models are estimated; later knits reuse the cached results. Close any open copy of the output files before knitting.
