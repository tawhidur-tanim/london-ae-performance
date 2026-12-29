# London A&E performance

Power BI report on A&E waits at the Royal Free and the other London trusts, using 32 months of NHS England figures loaded into SQL Server. The Royal Free's four-hour waits have improved but its 12-hour waits for a bed haven't.

[See the charts in your browser](https://tawhidur-tanim.github.io/london-ae-performance/)

![Power BI page on the Royal Free's four-hour and 12-hour waits](docs/power-bi-royal-free.jpg)

Dashed lines are the usual range (an XmR chart). Blue months are above it, or part of a run of seven or more months above the average. Orange is the same below.

![Power BI page comparing 17 London trusts](docs/power-bi-london.jpg)

The bar charts scroll to show the rest of the 17 trusts.

## What I found

From April to November 2024, 70.9% of Royal Free patients left A&E within four hours, with North Middlesex counted throughout. In the same months of 2026 it was 80.3%, the biggest rise of the 17 London trusts with a major A&E. In the major A&E departments alone it went from 56.5% to 70.7%. England went from 74.2% to 74.9%.

Over the same months, 12-hour waits for a bed went from 12,233 to 15,544. That is 28 to 29 per 100 patients admitted in 2024, 2025 and 2026. Admissions jumped from about 12% of attendances to 15% in June 2025, possibly a recording change. Per 100 attendances, the waits rose from 3.6 to 4.3. These waits count from the decision to admit, not from arrival.

North Middlesex joined the Royal Free in January 2025, and the published four-hour figure drops from 78.0% to 73.3% that month. With both counted throughout it goes from 72.6% to 73.3%.

## Data problems

- The usual range comes from April 2024 to March 2025. It ignores winter, and the Royal Free was already improving that year.
- Imperial published zero 12-hour waits from June 2025 to September 2026, and Croydon in June 2025. These look like missing data.
- Barking, Havering and Redbridge's admissions halved in November 2025, which pushes up its 12-hour rate.
- Sidcup urgent care centre is counted under Lewisham and Greenwich throughout. I inferred the move from the attendances. Without it the trust's four-hour figure would be up 8 points instead of 0.2.
- NHS England revises old months, so the report uses the latest file for each.

## Running it

Needs `sqlcmd` and SQL Server 2019 or later, which must be able to read the project folder.

```powershell
powershell -ExecutionPolicy Bypass -File run-all.ps1
```

It uses `localhost` and your Windows login. Add `-Server <name>` for another server, but only one you trust, because the scripts don't check its certificate.

Then open `power-bi/LondonAE.pbip` in Power BI Desktop, refresh and choose Windows sign-in. The server name is under Transform data > Edit parameters.

## How it works

Each CSV goes into a staging table and is checked against its own total row. Files that don't add up, list a trust twice or have the wrong month are refused and logged. The rest go into a star schema ([tables and columns](docs/data-dictionary.md)), and Power BI reads from the `report` schema.

`London Trust` in the Power BI model isn't linked to anything, so the London charts still show every trust when you pick one.

`tests/check_warehouse.sql` runs last. It checks the load, the merger totals and the 70.9% and 80.3% above, and tries to load some broken files.

## Source

NHS England, [A&E attendances and emergency admissions](https://www.england.nhs.uk/statistics/statistical-work-areas/ae-waiting-times-and-activity/). Trust totals only, no patient records. Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
