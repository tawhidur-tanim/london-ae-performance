# London A&E performance

Has the Royal Free's A&E performance really improved, or is it normal monthly variation? This loads 32 months of NHS England's published figures into a small SQL Server warehouse to find out.

![Report](docs/report.png)

## Findings

- **Four-hour waits improved by more than normal variation.** From April to November, 70.9% of patients left within four hours in 2024/25 and 80.3% in 2026/27.
- **Long waits for a bed did not.** Waits of 12 hours or more after the decision to admit were 28.0 per 100 admissions from A&E in 2024/25 and 28.8 in 2026/27.
- **The published trend is misleading around January 2025.** The Royal Free appears to drop from 78.0% to 73.3%. That is the month North Middlesex joined the trust. With both counted throughout, it rose from 72.6% to 73.3%.
- **The Royal Free improved the most in London, but long waits are still high.** Its four-hour figure rose more than any of the 17 London trusts with a major A&E. Its rate of 12-hour waits for a bed was the fourth highest.
- **Published figures change.** In 11 months where I had two versions of the file, 21 trust figures for attendances or four-hour waits were revised. The Royal Free's September 2025 figure went up by 0.54 percentage points.

The data shows what changed, not why.

## How it works

1. `dw.load_month` loads one file. It refuses a file that doesn't add up to its own total row, lists a trust twice or is for the wrong month.
2. Trust names and regions keep their history, so an old month still shows the name used then.
3. North Middlesex is counted under the Royal Free for the months before the merger.
4. The control limits (XmR) come from April 2024 to March 2025. Later months are compared with them. A run of seven months on one side of the average also counts as a change.
5. `export-dashboard.ps1` writes the figures for the web page, so the page shows only what the database calculated.

[Web page](docs/index.html) · [Data dictionary](docs/data-dictionary.md) · [Excel report](royal-free-ae-report.xlsx)

## Run it

You need SQL Server 2019 or later and `sqlcmd`. SQL Server must be able to read the project folder.

```powershell
powershell -ExecutionPolicy Bypass -File run-all.ps1
```

It connects to `localhost` with your Windows login. For another server, add `-Server <name>`.

The last script checks the result and stops with an error if anything is wrong.

## Limits

- Twelve months is a short baseline, and it doesn't allow for winter. The yearly comparison uses the same months for that reason.
- Some published zeros for 12-hour waits look like missing data: Croydon in June 2025, and Imperial from June 2025 to September 2026. They are kept as published.
- Only one merger is recorded, because it is the one that affects this question. Other trusts may have merged too.

## Data

NHS England, [A&E attendances and emergency admissions](https://www.england.nhs.uk/statistics/statistical-work-areas/ae-waiting-times-and-activity/). Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
