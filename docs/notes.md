# Notes

## Reading the charts

The dashed lines show the usual range. A month is blue if it is above that range, or in a run of seven or more months above the average. The range comes from only one year, April 2024 to March 2025, when the Royal Free was already improving.

The four-hour figure rose at nine of the 17 London trusts with a major A&E. England went from 74.2% to 74.9%.

North Middlesex joined the Royal Free in January 2025, and the published figure fell from 78.0% in December to 73.3%. Counting both hospitals in both months, it rose from 72.6%.

## Problems in the data

- **Missing 12-hour waits.** Imperial published zero from June 2025 to September 2026, and Croydon in June 2025.
- **Admissions.** The Royal Free's jumped from about 12% of attendances to 15% in June 2025, possibly a recording change. Barking, Havering and Redbridge's halved in November 2025, which pushes up its 12-hour rate.
- **Sidcup urgent care centre.** It seems to move into Lewisham and Greenwich's figures in October 2025, so I count it there throughout. Otherwise that trust would look 8 points better instead of 0.2.

## Loading

A file is refused if it doesn't add up to its own total row, has the wrong month or lists a trust twice. The checks run at the end of `run-all.ps1`. The tables are in the [data dictionary](data-dictionary.md).

## Another server

Add `-Server <name>` to the command, and change it in Power BI under Transform data > Edit parameters. The certificate isn't checked, so only use a server you trust.
