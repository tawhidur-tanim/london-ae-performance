-- XmR control chart. The limits come from the baseline months only and stay fixed after that.
-- 2.66 is the standard XmR multiplier for the average moving range.
use LondonAE;
go
create or alter function report.control_chart (@group_code varchar(10), @baseline_from date, @baseline_to date)
returns table as return
with monthly as (
    select month_start, within_4h_pct,
           abs(within_4h_pct - lag(within_4h_pct) over (order by month_start)) as moving_range,
           row_number() over (order by month_start) as n
    from report.like_for_like
    where group_code = @group_code
),
baseline as (
    select avg(within_4h_pct) as centre,
           2.66 * avg(case when month_start > @baseline_from then moving_range end) as spread
    from monthly
    where month_start between @baseline_from and @baseline_to
),
placed as (
    select m.*, b.centre, b.centre - b.spread as lower_limit, b.centre + b.spread as upper_limit,
           sign(m.within_4h_pct - b.centre) as side
    from monthly m cross join baseline b
),
-- n minus the row number within a side stays the same for months in a row, so it works as a run id.
runs as (
    select *, n - row_number() over (partition by side order by month_start) as run_id from placed
),
counted as (
    select *, count(*) over (partition by side, run_id) as run_length from runs
)
select month_start, within_4h_pct,
       cast(centre as decimal(5,2)) as centre,
       cast(lower_limit as decimal(5,2)) as lower_limit,
       cast(upper_limit as decimal(5,2)) as upper_limit,
       run_length,
       case when within_4h_pct > upper_limit then 'better: above the upper limit'
            when within_4h_pct < lower_limit then 'worse: below the lower limit'
            when run_length >= 7 and side = 1 then 'better: 7 or more months above the average'
            when run_length >= 7 and side = -1 then 'worse: 7 or more months below the average'
            else 'usual' end as reading
from counted;
go
select * from report.control_chart('RAL', '2024-04-01', '2025-03-01') order by month_start;
go
