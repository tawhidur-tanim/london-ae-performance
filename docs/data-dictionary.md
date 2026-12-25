# Data dictionary

Source columns are from NHS England's monthly A&E provider file. Figures are trust totals.

| Name here | Column in the source file | Meaning |
|---|---|---|
| `attendances` | A&E attendances Type 1, Type 2, Other | Patients who arrived without an appointment |
| `booked_attendances` | A&E attendances Booked Appointments | Patients who had a booked slot. Published separately, so both are added for the total |
| `over_4h`, `booked_over_4h` | Attendances over 4hrs | Patients who left A&E more than four hours after arriving |
| `within_4h_pct` | Calculated | 100 minus over four hours as a percentage of attendances, all department types |
| `waits_4_to_12h` | Patients who have waited 4-12 hs from DTA to admission | Counted from the decision to admit, not from arrival |
| `waits_over_12h` | Patients who have waited 12+ hrs from DTA to admission | As above |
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
| `dw.load_file` | file loaded or refused | `version` (1 is the first published file, 2 the latest) and why a file was refused |
| `dw.provider_successor` | trust or centre now counted under another trust | The trust it moved to and the date. The `report` views match it on trust code |

## The usual range

The middle line is the average of April 2024 to March 2025. The limits are 2.66 times the average month-to-month change above and below it.
