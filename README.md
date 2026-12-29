# London A&E performance

Are A&E waits at the Royal Free getting better? I used 32 months of NHS England figures to find out. The four-hour waits are, but the 12-hour waits for a bed aren't.

SQL Server and Power BI. [See the charts in your browser](https://tawhidur-tanim.github.io/london-ae-performance/).

![Power BI page on the Royal Free's A&E waits](docs/power-bi-royal-free.jpg)

## What I found

| Royal Free, April to November | 2024 | 2026 |
|---|---|---|
| Left A&E within four hours | 70.9% | 80.3% |
| Waits over 12 hours for a bed, after the decision to admit | 12,233 | 15,544 |
| The same, for every 100 admitted | 28.0 | 28.8 |

The four-hour rise is the biggest of the 17 London trusts with a major A&E. North Middlesex joined the Royal Free in January 2025, so I count it throughout.

![Power BI page comparing the London trusts](docs/power-bi-london.jpg)

Imperial's 12-hour figure is too low, because months of its data are missing. The [notes](docs/notes.md) cover this and other problems in the data.

## How it works

```mermaid
flowchart LR
    csv[Monthly files] --> check{Adds up to its<br>own total row?}
    check -- no --> log[Refused and logged]
    check -- yes --> star[(Star schema)]
    star --> bi[Power BI]
    star --> web[Web page]
```

## Run it

You need `sqlcmd` and SQL Server 2019 or later, able to read the project folder.

```powershell
powershell -ExecutionPolicy Bypass -File run-all.ps1
```

This rebuilds the tables in a database called `LondonAE` on `localhost`, using your Windows login. Then open `power-bi/LondonAE.pbip` and refresh.

## Source

NHS England, [A&E attendances and emergency admissions](https://www.england.nhs.uk/statistics/statistical-work-areas/ae-waiting-times-and-activity/). No patient records. Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
