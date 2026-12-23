# London A&E performance

The Royal Free's four-hour A&E figures have been going up. This Power BI report checks whether that is a real improvement or just the normal ups and downs from month to month. It uses 32 months of published NHS England figures, stored in a SQL Server database.

![Power BI page on the Royal Free's four-hour and 12-hour waits](docs/power-bi-royal-free.jpg)

![Power BI page comparing 17 London trusts](docs/power-bi-london.jpg)

You can also see the same charts on a [web page](https://tawhidur-tanim.github.io/london-ae-performance/) if you don't have Power BI.

## What it shows

The improvement in four-hour waits looks real. Between April and November 2024, 70.9% of patients left A&E within four hours. In the same months of 2026 it was 80.3%, the biggest rise of the 17 London trusts with a major A&E. If you leave out the urgent care centres and only count the major A&E departments, it went from 56.5% to 70.7%, which is also the biggest rise. In the top chart, the dashed lines mark how much the figure would normally move, and the blue months are the ones that did better than that or were part of a long run above average.

Waiting for a bed is a different story. In all three years, about 28 to 29 patients waited 12 hours or more for a bed for every 100 admitted. That was the fourth highest rate of the 17 trusts in 2026. The number of these waits went up from 12,233 to 15,544, but the trust also admitted more patients, so the rate barely moved.

January 2025 needs some care. The published figures make it look as if the Royal Free dropped from 78.0% to 73.3% that month, but that is when North Middlesex joined the trust. If you count both hospitals' figures all the way through, it went up slightly, from 72.6% to 73.3%.

You can pick another trust from the list to see its charts.

## What to be careful about

The figures show what changed, but they can't say why. I set the normal range using only twelve months, which is short and doesn't allow for winter, so the yearly comparison uses the same months each year.

Some of the published zeros for 12-hour waits look like missing data to me: Croydon in June 2025, and Imperial from June 2025 to September 2026. I left them as they were published. NHS England also goes back and corrects its figures. I had two versions of the file for 11 of the months, and 21 trust figures for attendances or four-hour waits had changed between them.

Admissions from A&E at the Royal Free jumped in June 2025, from about 12% of attendances to 15%. If that is a change in how they are recorded, the 12-hour rate looks better than it really is.

Lewisham and Greenwich needed the same care as the Royal Free. In October 2025 its attendances jumped by about 8,500 a month, just as an urgent care centre in Sidcup stopped reporting its own. I couldn't find an announcement, but the numbers match, so I count the centre under the trust all the way through. Without that, the trust's four-hour figure looks 8 points better when it has hardly changed.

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
```

Each monthly file goes into a staging table first. If it doesn't add up to its own total row, lists a trust twice or is for the wrong month, it is refused and only the log changes. Good files then go into the tables below, and loading the same file twice adds nothing.

The views in the `report` schema work out the percentages, the normal range, the London ranking and the yearly comparison. They count North Middlesex under the Royal Free, and the Sidcup centre under Lewisham and Greenwich, for the months before they moved. Power BI reads the ones with names starting `dashboard_`.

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

The report has one main table, `A&E`, with a row for each trust and month. It is linked to `Month` and `Trust`, which do the filtering. There is a second list of trusts called `London Trust` that isn't linked to anything, so the London charts keep showing all 17 trusts when you pick one. The percentages are worked out from the totals, because averaging the monthly percentages would give small months too much weight.

### The normal range

The dashed lines come from an XmR chart. The middle line is the average from April 2024 to March 2025, and the limits sit 2.66 times the average month-to-month change above and below it. I count a month as a real change if it falls outside those limits, or if it is in a run of seven or more months on the same side of the middle line.

### Checks

The script in `tests/check_warehouse.sql` stops with an error if something is wrong. It looks for missing months, trust histories that overlap, totals that change when the merger is adjusted for, and figures that don't match ones worked out by hand. It also tries to load a deliberately broken file to make sure it gets refused.

There is more detail in the [data dictionary](docs/data-dictionary.md).

## Data source

All the figures come from NHS England's [A&E attendances and emergency admissions](https://www.england.nhs.uk/statistics/statistical-work-areas/ae-waiting-times-and-activity/) statistics. Each row is one trust's total for one month, so there is no patient data. Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
