# London A&E performance

Is the Royal Free's A&E really getting better, or is it just normal ups and downs? This Power BI report answers that with 32 months of published NHS England figures from a SQL Server database.

![Power BI page on the Royal Free's four-hour and 12-hour waits](docs/power-bi-royal-free.jpg)

![Power BI page comparing 17 London trusts](docs/power-bi-london.jpg)

The same charts and figures are on a [web page you can try](https://tawhidur-tanim.github.io/london-ae-performance/), with no software needed.

## What it shows

- **Four-hour waits improved.** The top chart shows the share of patients who left A&E within four hours. The dashed lines are the range you would expect from normal variation. Blue months are better than that range or part of a long run above average. From April to November, the figure was 70.9% in 2024 and 80.3% in 2026.
- **Long waits for a bed did not.** About 28 to 29 patients waited 12 hours or more for a bed for every 100 admitted, in all three years.
- **The Royal Free had London's biggest four-hour improvement,** out of 17 trusts with a major A&E. Its rate of 12-hour waits was still the fourth highest. Choosing another trust from the list shows its own charts.
- **The published trend is misleading around January 2025.** The Royal Free appears to drop from 78.0% to 73.3%. That is the month North Middlesex joined the trust. With both counted throughout, it rose from 72.6% to 73.3%.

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

### Open the Power BI report

1. Open `power-bi/LondonAE.pbip` in Power BI Desktop and choose **Refresh**.
2. If it asks how to sign in, choose Windows. A local SQL Server without a trusted certificate also brings up a message about encryption.
3. For a server other than `localhost`, change the `Server` parameter under **Transform data > Edit parameters**.

## How it works

```mermaid
flowchart LR
    A[43 monthly CSV files] --> B[staging.monthly_file]
    B -->|"checked against the file's own total"| C[dw tables]
    C --> D[report views]
    D --> E[Power BI report]
    D --> F[docs/data.js]
    F --> G[Web page]
```

1. **Load.** `dw.load_month` reads one file into a staging table. It refuses a file that doesn't add up to its own total row, lists a trust twice or is for the wrong month. A refused file changes nothing except the log.
2. **Store.** Good files go into the tables below. Loading the same file twice adds nothing.
3. **Calculate.** Views and a function in the `report` schema work out the percentages, control limits, London ranking and yearly comparison. North Middlesex is counted under the Royal Free for the months before the merger.
4. **Show.** The Power BI report reads the `report.dashboard_*` tables and views. `export-dashboard.ps1` writes the same figures to `docs/data.js`, and `docs/page.js` draws them on the web page with [Chart.js](https://www.chartjs.org).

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
