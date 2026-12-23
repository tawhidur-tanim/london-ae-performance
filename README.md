# London A&E performance

Is the Royal Free's A&E really getting better, or is it just normal ups and downs? This project answers that with 32 months of published NHS England figures, a SQL Server database, a Chart.js web page and a Power BI report.

**[Open the web page](https://tawhidur-tanim.github.io/london-ae-performance/)**

![Web page showing Royal Free London's four-hour and 12-hour waits](docs/page-top.png)

## What the page shows

- **Four-hour waits improved.** The top chart shows the share of patients who left A&E within four hours. The dashed lines are the range you would expect from normal variation. Blue months are better than that range or part of a long run above average. From April to November, the figure was 70.9% in 2024 and 80.3% in 2026.
- **Long waits for a bed did not.** About 28 to 29 patients waited 12 hours or more for a bed for every 100 admitted, in all three years.
- **The published trend is misleading around January 2025.** The Royal Free appears to drop from 78.0% to 73.3%. That is the month North Middlesex joined the trust. With both counted throughout, it rose from 72.6% to 73.3%.

The page also compares London's 17 trusts with a major A&E. The Royal Free had the biggest four-hour improvement, but its rate of 12-hour waits was the fourth highest. Choosing a trust from the list, or selecting its bar, shows its own charts.

![Change in four-hour performance for 17 London trusts](docs/page-london.png)

The page is [online here](https://tawhidur-tanim.github.io/london-ae-performance/). It also works offline: download the project and open `docs/index.html`.

## Limits

- The data shows what changed, not why.
- Twelve months is a short period for setting the normal range, and it doesn't allow for winter. The yearly comparison uses the same months for that reason.
- Some published zeros for 12-hour waits look like missing data: Croydon in June 2025, and Imperial from June 2025 to September 2026. They are kept as published.
- Only one merger is recorded, because it is the one that affects this question. Other trusts may have merged too.
- Published figures change. In 11 months where I had two versions of the file, 21 trust figures for attendances or four-hour waits were revised.

## Data

NHS England, [A&E attendances and emergency admissions](https://www.england.nhs.uk/statistics/statistical-work-areas/ae-waiting-times-and-activity/). Each row in a file is one trust's total for one month, so there is no patient data. Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).

## Run it

You need SQL Server 2019 or later and `sqlcmd`. SQL Server must be able to read the project folder.

```powershell
powershell -ExecutionPolicy Bypass -File run-all.ps1
```

It connects to `localhost` with your Windows login. For another server, add `-Server <name>`.

## Power BI report

`power-bi/LondonAE.pbip` shows the same charts and figures as the web page, on two pages. It reads the database directly.

![Power BI page on the Royal Free's four-hour and 12-hour waits](docs/power-bi-royal-free.jpg)

![Power BI page comparing 17 London trusts](docs/power-bi-london.jpg)

To open it:

1. Run the scripts above first.
2. Open `LondonAE.pbip` in Power BI Desktop and choose **Refresh**. If it asks how to sign in, choose Windows. A local SQL Server without a trusted certificate also brings up a message about encryption.
3. For a server other than `localhost`, change the `Server` parameter under **Transform data > Edit parameters**.

## How it works

```mermaid
flowchart LR
    A[43 monthly CSV files] --> B[staging.monthly_file]
    B -->|"checked against the file's own total"| C[dw tables]
    C --> D[report views]
    D --> E[docs/data.js]
    E --> F[Web page]
    D --> G[Power BI report]
```

1. **Load.** `dw.load_month` reads one file into a staging table. It refuses a file that doesn't add up to its own total row, lists a trust twice or is for the wrong month. A refused file changes nothing except the log.
2. **Store.** Good files go into the tables below. Loading the same file twice adds nothing.
3. **Calculate.** Views and a function in the `report` schema work out the percentages, control limits, London ranking and yearly comparison. North Middlesex is counted under the Royal Free for the months before the merger.
4. **Show.** `export-dashboard.ps1` writes the results to `docs/data.js`. `docs/page.js` draws them with [Chart.js](https://www.chartjs.org). The Power BI report reads the same `report.dashboard_*` tables and views, so both show the same figures.

### Tables

```mermaid
erDiagram
    dim_month ||--o{ load_file : "month_key"
    load_file ||--o{ fact_department : "file_key"
    load_file ||--o{ fact_provider : "file_key"
    dim_month ||--o{ fact_department : "month_key"
    dim_month ||--o{ fact_provider : "month_key"
    dim_provider ||--o{ fact_department : "provider_key"
    dim_provider ||--o{ fact_provider : "provider_key"
    dim_department ||--o{ fact_department : "department_key"
```

| Table | One row for each | Holds |
|---|---|---|
| `dw.fact_department` | file, trust and department type | Attendances, waits over four hours, admissions from A&E |
| `dw.fact_provider` | file and trust | Waits for a bed, which are only published for the whole trust |
| `dw.dim_provider` | version of a trust's name or region | The dates each version applied, so an old month still shows the name used then |
| `dw.dim_month` | month | Financial year and month name |
| `dw.dim_department` | department type | Major A&E, single specialty, or other |
| `dw.load_file` | file loaded or refused | Which version of the figures it was, and why a file was refused |
| `dw.provider_successor` | trust that joined another | The merger date. It is matched on trust code in the `report` views |

### Power BI model

One fact table (`A&E`, a row per trust and month) is related to two dimensions, `Month` and `Trust`. Filters run from the dimensions to the fact table. A second copy of the trust list, `London Trust`, has no relationship, so the London charts can show all 17 trusts while one is selected. Percentages are measures that divide totals, not averages of monthly percentages.

### Control limits

The chart is an XmR chart. The centre line is the average of April 2024 to March 2025. The limits are 2.66 times the average month-to-month change on either side of it. A month counts as a real change if it falls outside the limits, or if it is part of a run of seven or more months on one side of the centre.

### Checks

`tests/check_warehouse.sql` stops with an error if a month is missing, a trust's history overlaps, the merger adjustment changes the overall totals, a figure worked out by hand doesn't match, or a deliberately broken file gets through.

More detail is in the [data dictionary](docs/data-dictionary.md).
