# Data dictionary

Source columns are from NHS England's monthly A&E provider file. The figures cover all patients at a trust, not individual people.

| Name here | Column in the source file | Meaning |
|---|---|---|
| `attendances` | A&E attendances Type 1, Type 2, Other | Patients who arrived without an appointment |
| `booked_attendances` | A&E attendances Booked Appointments | Patients who had a booked slot. Published separately, so both are added for the total |
| `over_4h`, `booked_over_4h` | Attendances over 4hrs | Patients who left A&E more than four hours after arriving |
| `within_4h_pct` | Calculated | 100 minus over four hours as a percentage of attendances, all department types |
| `waits_4_to_12h` | Patients who have waited 4-12 hs from DTA to admission | Counted from the decision to admit, not from arrival |
| `waits_over_12h` | Patients who have waited 12+ hrs from DTA to admission | Counted from the decision to admit, not from arrival |
| `emergency_admissions` | Emergency admissions via A&E | Admissions that came through A&E |
| `other_emergency_admissions` | Other emergency admissions | Emergency admissions that didn't come through A&E |
| `provider_code` | Org Code | Organisation code, for example `RAL` for the Royal Free |
| `region` | Parent Org | NHS England region |

## Department types

| Key | Meaning |
|---|---|
| 1 | Type 1: major A&E, consultant led, open 24 hours |
| 2 | Type 2: single specialty, such as eyes |
| 3 | Other: urgent treatment centres and minor injury units |

## Tables

- `dw.fact_department`: one row per file, trust and department type.
- `dw.fact_provider`: one row per file and trust, for figures not split by department.
- `dw.dim_provider`: one row per version of a trust's name or region, with `valid_from` and `valid_to`.
- `dw.load_file`: one row per file loaded or refused. `version` 1 is the first published file and 2 is the latest available.
- `dw.provider_successor`: trusts and centres whose patients are now counted under another trust, and when that started.
