-- Only London trusts with a major A&E (type 1). Mergers are already adjusted for in like_for_like.
use LondonAE;
go
create or alter view report.london_ranking as
with london as (
    select l.*, p.provider_name
    from report.like_for_like l
    join dw.dim_provider p on p.provider_code = l.group_code and p.is_current = 1
    where p.region = 'LONDON' and l.type1_attendances > 0
)
select month_start, group_code, provider_name, attendances, within_4h_pct,
       rank() over (partition by month_start order by 1.0 * over_4h / attendances) as london_rank,
       count(*) over (partition by month_start) as trusts,
       within_4h_pct - lag(within_4h_pct, 12) over (partition by group_code order by month_start) as change_on_year,
       case when count(*) over (partition by group_code order by month_start rows 11 preceding) = 12
            then cast(100 - 100.0 * sum(over_4h) over (partition by group_code order by month_start rows 11 preceding)
                           / sum(attendances) over (partition by group_code order by month_start rows 11 preceding) as decimal(5,2)) end as last_12_months_pct
from london;
go
select * from report.london_ranking where month_start = (select max(month_start) from report.london_ranking) order by london_rank;

select month_start, london_rank, trusts, within_4h_pct, change_on_year from report.london_ranking where group_code = 'RAL' order by month_start;
go
