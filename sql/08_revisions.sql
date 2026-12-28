-- Trust months where the latest file differs from the first published one.
use LondonAE;
go
create or alter view report.revisions as
with both_versions as (
    select m.month_start, p.provider_code, p.provider_name, l.version,
           sum(f.attendances + f.booked_attendances) as attendances,
           sum(f.over_4h + f.booked_over_4h) as over_4h
    from dw.fact_department f
    join dw.load_file l on l.file_key = f.file_key
    join dw.dim_provider p on p.provider_key = f.provider_key
    join dw.dim_month m on m.month_key = f.month_key
    group by m.month_start, p.provider_code, p.provider_name, l.version
)
select a.month_start, a.provider_code, a.provider_name,
       a.attendances as attendances_first, b.attendances as attendances_latest,
       a.over_4h as over_4h_first, b.over_4h as over_4h_latest,
       cast(100.0 * a.over_4h / nullif(a.attendances, 0)
          - 100.0 * b.over_4h / nullif(b.attendances, 0) as decimal(6,2)) as change_in_pct_points
from both_versions a
join both_versions b on b.month_start = a.month_start and b.provider_code = a.provider_code and b.version = 2
where a.version = 1 and (a.attendances <> b.attendances or a.over_4h <> b.over_4h);
go
select * from report.revisions order by month_start, provider_code;
go
