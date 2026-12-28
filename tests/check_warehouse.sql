use LondonAE;
go
set nocount on;

if not exists (select 1 from dw.load_file where status = 'loaded')
    throw 51011, 'No files were loaded. Can SQL Server read the data folder?', 1;

if exists (select 1 from dw.load_file where status = 'rejected')
    throw 51000, 'A monthly file was rejected. See dw.load_file.', 1;

-- Every month needs a latest file. Only some have a first published one.
if (select count(*) from dw.load_file where version = 2)
   <> (select datediff(month, '2024-04-01', max(m.month_start)) + 1
       from dw.load_file l join dw.dim_month m on m.month_key = l.month_key)
    throw 51001, 'A month is missing.', 1;

if exists (
    select 1 from dw.load_file l
    where l.rows_loaded <> (select count(*) from dw.fact_provider f where f.file_key = l.file_key)
       or l.rows_loaded * 3 <> (select count(*) from dw.fact_department f where f.file_key = l.file_key)
) throw 51012, 'Some trusts in a file were not loaded.', 1;

-- Each row should end the day before the next one starts.
if exists (
    select 1 from (
        select valid_to, lead(valid_from) over (partition by provider_code order by valid_from) as next_from from dw.dim_provider
    ) x where next_from is not null and valid_to <> dateadd(day, -1, next_from)
) throw 51002, 'Provider history has a gap or an overlap.', 1;

if exists (select provider_code from dw.dim_provider group by provider_code having sum(is_current) <> 1)
    throw 51003, 'A provider does not have exactly one current row.', 1;

-- Moving North Middlesex and Sidcup under other trusts shouldn't change the monthly totals.
if exists (
    select 1
    from (select month_key, sum(attendances) a, sum(over_4h) o, sum(waits_over_12h) w from report.trust_month group by month_key) t
    join (select month_key, sum(attendances) a, sum(over_4h) o, sum(waits_over_12h) w from report.like_for_like group by month_key) l
      on l.month_key = t.month_key
    where t.a <> l.a or t.o <> l.o or t.w <> l.w
) throw 51004, 'Like-for-like totals do not match the published totals.', 1;

-- Royal Free row in the October 2026 file: 28795+583+16704+181+5+177 = 46445
if (select attendances from report.trust_month where provider_code = 'RAL' and month_key = 202610) <> 46445
    throw 51005, 'October 2026 attendances are wrong.', 1;

-- The two four-hour figures in the README, April to November.
if not exists (select 1 from report.yearly_waits where group_code = 'RAL' and financial_year = '2024/25' and within_4h_pct = 70.9)
    throw 51009, 'The Royal Free four-hour figure for 2024 is not 70.9.', 1;
if not exists (select 1 from report.yearly_waits where group_code = 'RAL' and financial_year = '2026/27' and within_4h_pct = 80.3)
    throw 51010, 'The Royal Free four-hour figure for 2026 is not 80.3.', 1;

-- These two are level at two decimals, so the order has to come from the full figures.
if not exists (select 1 from report.london_ranking where group_code = 'RYJ' and month_start = '2026-02-01' and london_rank = 5)
   or not exists (select 1 from report.london_ranking where group_code = 'RAL' and month_start = '2026-02-01' and london_rank = 6)
    throw 51013, 'The February 2026 London ranks are wrong.', 1;

-- Loading the same file again should do nothing.
declare @files int = (select count(*) from dw.load_file), @rows int = (select count(*) from dw.fact_department);
exec dw.load_month '2026-10-01', 2, N'$(DataFolder)/latest/2026-10.csv';
if @files <> (select count(*) from dw.load_file) or @rows <> (select count(*) from dw.fact_department)
    throw 51006, 'Loading the same file twice added rows.', 1;

-- These should all be refused and leave no rows behind: a wrong total, a wrong month and a trust listed twice.
declare @providers int = (select count(*) from dw.dim_provider);
exec dw.load_month '2028-03-01', 1, N'$(DataFolder)/../tests/files/wrong-total.csv';
exec dw.load_month '2028-02-01', 1, N'$(DataFolder)/../tests/files/wrong-total.csv';
exec dw.load_month '2028-03-01', 2, N'$(DataFolder)/../tests/files/listed-twice.csv';
if not exists (select 1 from dw.load_file where month_key = 202803 and version = 1 and message like 'attendances add up to%')
   or not exists (select 1 from dw.load_file where month_key = 202802 and message like 'wrong month%')
   or not exists (select 1 from dw.load_file where month_key = 202803 and version = 2 and message like 'same trust listed twice%')
    throw 51007, 'A broken file was not refused.', 1;
if @rows <> (select count(*) from dw.fact_department) or @providers <> (select count(*) from dw.dim_provider)
    throw 51008, 'A refused file left rows behind.', 1;
delete dw.load_file where status = 'rejected';

print 'All checks passed.';
go
