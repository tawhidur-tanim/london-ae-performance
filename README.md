# London A&E performance

This Power BI report looks at whether A&E waiting times at the Royal Free are improving. It uses 32 months of published NHS England figures, which I loaded into a SQL Server database. The short answer is that four-hour waits are improving, but 12-hour waits for a bed are not.

**[See the charts in your browser](https://tawhidur-tanim.github.io/london-ae-performance/)**, no Power BI needed.

![Power BI page on the Royal Free's four-hour and 12-hour waits](docs/power-bi-royal-free.jpg)

![Power BI page comparing 17 London trusts](docs/power-bi-london.jpg)

The two bar charts on the London page scroll to show all 17 trusts.

## What I found

Four-hour waits have improved. From April to November 2024, 70.9% of patients left A&E within four hours. In the same months of 2026 it was 80.3%. That is the biggest rise of the 17 London trusts with a major A&E. Counting only the major A&E departments, without the urgent care centres, it went from 56.5% to 70.7%, which is also the biggest rise. Across England, with all departments counted, the four-hour figure only went from 74.2% to 74.9%.

Waits of 12 hours or more for a bed have not improved. There were 12,233 from April to November 2024 and 15,544 in the same months of 2026. For every 100 patients admitted, that is about 28 to 29 in each of the three years, the fourth highest of the published rates in London in 2026. Admissions at the Royal Free jumped in June 2025, from about 12% of A&E attendances to 15%. If that was a change in recording, the 12-hour rate has actually got worse. For every 100 A&E attendances, which leaves admissions out of it, these waits rose from 3.6 to 4.3.

The published four-hour figure drops from 78.0% to 73.3% in January 2025. That is the month North Middlesex joined the Royal Free. With both hospitals counted before and after, it goes from 72.6% to 73.3%.

In the first chart, the dashed lines show the usual range. Blue months are above it, or in a run of seven or more months above the average. Orange months are the same but below.

## Notes on the data

The usual range comes from only twelve months and doesn't allow for winter. That is why I compared the same months each year. The Royal Free was also already improving during those twelve months, so the range is only a rough guide.

12-hour rates are hard to compare between trusts. Imperial published zeros from June 2025 to September 2026 and Croydon did in June 2025, which look like missing data. Admissions at Barking, Havering and Redbridge halved in November 2025, which pushes its rate up.

In October 2025, attendances at Lewisham and Greenwich went up by about 8,500 a month, and an urgent care centre in Sidcup stopped reporting separately. I couldn't find an announcement, but the numbers match, so I count the centre under the trust for all 32 months. Otherwise the trust's four-hour figure would be up 8 points instead of 0.2.

NHS England corrects its figures later. I had two versions of the file for 11 months. Across England, 21 monthly trust figures for attendances or four-hour waits were different.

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

The views in the `report` schema work out the percentages, the usual range, the London ranking and the yearly comparison. They count North Middlesex under the Royal Free, and the Sidcup centre under Lewisham and Greenwich, for the months before they moved. Power BI reads `dashboard_trust`, `dashboard_calendar` and `dashboard_trust_month`.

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
| `dw.provider_successor` | trust or centre now counted under another trust | The trust it moved to and the date. The `report` views match it on trust code |

### Power BI model

The report has one main table, `A&E`, with a row for each trust and month. It is linked to `Month` and `Trust`, which do the filtering. There is a second list of trusts called `London Trust` that isn't linked to anything, so the London charts keep showing all 17 trusts when you pick one. Percentages are worked out from the totals, not by averaging the monthly percentages.

### The usual range

The dashed lines come from an XmR chart. The middle line is the average from April 2024 to March 2025, and the limits sit 2.66 times the average month-to-month change above and below it. I count a month as a real change if it falls outside those limits, or if it is in a run of seven or more months on the same side of the middle line.

### Checks

The script in `tests/check_warehouse.sql` stops with an error if something is wrong. It looks for missing months, trust histories that overlap, totals that change when the merger is adjusted for, an attendance total that doesn't match one added up by hand, and changes to the 70.9% and 80.3% above. It also tries to load a deliberately broken file to make sure it gets refused.

There is more detail in the [data dictionary](docs/data-dictionary.md).

## Data source

All the figures come from NHS England's [A&E attendances and emergency admissions](https://www.england.nhs.uk/statistics/statistical-work-areas/ae-waiting-times-and-activity/) statistics. Each row is one trust's total for one month, so there is no patient data. Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
