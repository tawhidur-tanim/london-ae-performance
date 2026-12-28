-- April to November only, because 2026 stops at November.
use LondonAE;
go
create or alter view report.yearly_waits as
select m.financial_year, l.group_code,
       sum(l.attendances) as attendances,
       cast(100 - 100.0 * sum(l.over_4h) / nullif(sum(l.attendances), 0) as decimal(5,1)) as within_4h_pct,
       sum(l.admissions_from_ae) as admissions_from_ae,
       sum(l.waits_over_12h) as waits_over_12h,
       cast(100.0 * sum(l.waits_over_12h) / nullif(sum(l.admissions_from_ae), 0) as decimal(5,1)) as over_12h_pct_of_admissions,
       -- Doesn't use admissions, in case the way they are recorded changed.
       cast(100.0 * sum(l.waits_over_12h) / nullif(sum(l.attendances), 0) as decimal(5,1)) as over_12h_pct_of_attendances
from report.like_for_like l
join dw.dim_month m on m.month_key = l.month_key
where month(l.month_start) between 4 and 11
group by m.financial_year, l.group_code;
go
select * from report.yearly_waits where group_code = 'RAL' order by financial_year;

select m.financial_year,
       cast(100 - 100.0 * sum(t.over_4h) / sum(t.attendances) as decimal(5,1)) as within_4h_pct,
       sum(t.waits_over_12h) as waits_over_12h,
       cast(100.0 * sum(t.waits_over_12h) / sum(t.admissions_from_ae) as decimal(5,1)) as over_12h_pct_of_admissions,
       cast(100.0 * sum(t.waits_over_12h) / sum(t.attendances) as decimal(5,1)) as over_12h_pct_of_attendances
from report.trust_month t
join dw.dim_month m on m.month_key = t.month_key
where month(t.month_start) between 4 and 11
group by m.financial_year order by m.financial_year;
go
