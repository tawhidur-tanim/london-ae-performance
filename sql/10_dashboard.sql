-- The web page and the Power BI report both read from here, so their figures match.
use LondonAE;
go
create or alter view report.dashboard_trust as
select r.group_code as trust_code, isnull(n.short_name, r.provider_name) as trust
from report.london_ranking r
left join (values
    ('RF4', 'Barking, Havering and Redbridge'), ('R1H', 'Barts Health'), ('RQM', 'Chelsea and Westminster'),
    ('RJ6', 'Croydon'), ('RVR', 'Epsom and St Helier'), ('RJ1', 'Guy''s and St Thomas'''), ('RQX', 'Homerton'),
    ('RYJ', 'Imperial College'), ('RJZ', 'King''s College Hospital'), ('RAX', 'Kingston and Richmond'),
    ('RJ2', 'Lewisham and Greenwich'), ('R1K', 'London North West'), ('RAL', 'Royal Free London'), ('RJ7', 'St George''s'),
    ('RAS', 'Hillingdon'), ('RRV', 'University College London'), ('RKE', 'Whittington Health')
) n (trust_code, short_name) on n.trust_code = r.group_code
where r.month_start = (select max(month_start) from report.london_ranking);
go
create or alter view report.dashboard_calendar as
select month_start, month_name, financial_year,
       cast(case when month(month_start) between 4 and 11 then 1 else 0 end as bit) as is_april_to_november
from dw.dim_month
where month_start <= (select max(month_start) from report.like_for_like);
go
-- A table because working out the limits for every trust is slow.
drop table if exists report.dashboard_trust_month;
select d.trust_code, l.month_start, l.attendances, l.over_4h, l.waits_over_12h, l.admissions_from_ae,
       c.centre, c.lower_limit, c.upper_limit, c.reading, r.london_rank,
       t.attendances as attendances_as_published, t.over_4h as over_4h_as_published
into report.dashboard_trust_month
from report.dashboard_trust d
cross apply report.control_chart(d.trust_code, '2024-04-01', '2025-03-01') c
join report.like_for_like l on l.group_code = d.trust_code and l.month_start = c.month_start
join report.london_ranking r on r.group_code = d.trust_code and r.month_start = c.month_start
join report.trust_month t on t.provider_code = d.trust_code and t.month_start = c.month_start;
go
create or alter procedure report.dashboard_json as
begin
    set nocount on;
    declare @json nvarchar(max) = (
        select
            (select convert(char(7), max(month_start), 126) from report.dashboard_calendar) as latest_month,
            json_query((
                select d.trust_code as code, d.trust as name,
                    json_query((
                        select convert(char(7), m.month_start, 126) as month,
                               cast(100 - 100.0 * m.over_4h / m.attendances as decimal(7,4)) as within_4h_pct,
                               cast(100 - 100.0 * m.over_4h_as_published / m.attendances_as_published as decimal(7,4)) as as_published,
                               m.centre, m.lower_limit, m.upper_limit, m.reading, m.london_rank,
                               cast(100.0 * m.waits_over_12h / nullif(m.admissions_from_ae, 0) as decimal(7,4)) as waits_12h_per_100
                        from report.dashboard_trust_month m where m.trust_code = d.trust_code
                        order by m.month_start for json path
                    )) as months,
                    json_query((
                        select c.financial_year as year, sum(m.attendances) as attendances,
                               cast(100 - 100.0 * sum(m.over_4h) / sum(m.attendances) as decimal(7,4)) as within_4h_pct,
                               sum(m.waits_over_12h) as waits_over_12h,
                               cast(100.0 * sum(m.waits_over_12h) / nullif(sum(m.admissions_from_ae), 0) as decimal(7,4)) as waits_12h_per_100
                        from report.dashboard_trust_month m
                        join report.dashboard_calendar c on c.month_start = m.month_start and c.is_april_to_november = 1
                        where m.trust_code = d.trust_code
                        group by c.financial_year order by c.financial_year for json path
                    )) as april_to_november
                from report.dashboard_trust d order by d.trust for json path
            )) as trusts
        for json path, without_array_wrapper
    );
    select @json as dashboard;
end;
go
