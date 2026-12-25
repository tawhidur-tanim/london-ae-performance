use LondonAE;
go
-- One row per trust and month, from the newest version of each file.
create or alter view report.trust_month as
with newest as (
    select month_key, max(version) as version from dw.load_file where status = 'loaded' group by month_key
),
departments as (
    select f.file_key, f.provider_key, f.month_key,
           sum(f.attendances + f.booked_attendances) as attendances,
           sum(f.over_4h + f.booked_over_4h) as over_4h,
           sum(case when f.department_key = 1 then f.attendances + f.booked_attendances else 0 end) as type1_attendances,
           sum(case when f.department_key = 1 then f.over_4h + f.booked_over_4h else 0 end) as type1_over_4h,
           sum(f.emergency_admissions) as admissions_from_ae
    from dw.fact_department f
    group by f.file_key, f.provider_key, f.month_key
)
select m.month_start, m.month_key, p.provider_code, p.provider_name, p.region,
       d.attendances, d.over_4h, d.type1_attendances, d.type1_over_4h, d.admissions_from_ae,
       b.waits_4_to_12h, b.waits_over_12h
from newest n
join dw.load_file l on l.month_key = n.month_key and l.version = n.version and l.status = 'loaded'
join departments d on d.file_key = l.file_key
join dw.fact_provider b on b.file_key = d.file_key and b.provider_key = d.provider_key and b.month_key = d.month_key
join dw.dim_provider p on p.provider_key = d.provider_key
join dw.dim_month m on m.month_key = d.month_key;
go
-- Same figures, but a trust that merged later is counted under the one it joined from the start.
create or alter view report.like_for_like as
select t.month_start, t.month_key, g.group_code,
       sum(t.attendances) as attendances, sum(t.over_4h) as over_4h,
       sum(t.type1_attendances) as type1_attendances, sum(t.type1_over_4h) as type1_over_4h,
       sum(t.waits_over_12h) as waits_over_12h, sum(t.admissions_from_ae) as admissions_from_ae,
       cast(100 - 100.0 * sum(t.over_4h) / nullif(sum(t.attendances), 0) as decimal(5,2)) as within_4h_pct
from report.trust_month t
left join dw.provider_successor s on s.provider_code = t.provider_code
cross apply (select isnull(s.successor_code, t.provider_code)) g(group_code)
group by t.month_start, t.month_key, g.group_code;
go
-- Royal Free either side of the merger
select l.month_start,
       cast(100 - 100.0 * t.over_4h / t.attendances as decimal(5,1)) as as_published,
       cast(l.within_4h_pct as decimal(5,1)) as like_for_like,
       t.attendances as attendances_published, l.attendances as attendances_like_for_like
from report.like_for_like l
join report.trust_month t on t.month_key = l.month_key and t.provider_code = l.group_code
where l.group_code = 'RAL' and l.month_start between '2024-10-01' and '2025-03-01'
order by l.month_start;
go
