-- Stops with an error if any check fails.
USE LondonAE;
GO
SET NOCOUNT ON;

IF EXISTS (SELECT 1 FROM dw.load_file WHERE status = 'rejected')
    THROW 51000, 'A monthly file was rejected. See dw.load_file.', 1;

IF (SELECT COUNT(DISTINCT month_key) FROM dw.load_file)
   <> (SELECT DATEDIFF(MONTH, MIN(m.month_start), MAX(m.month_start)) + 1 FROM dw.load_file l JOIN dw.dim_month m ON m.month_key = l.month_key)
    THROW 51001, 'A month is missing.', 1;

-- Each row should end the day before the next one starts.
IF EXISTS (
    SELECT 1 FROM (
        SELECT valid_to, LEAD(valid_from) OVER (PARTITION BY provider_code ORDER BY valid_from) AS next_from FROM dw.dim_provider
    ) x WHERE next_from IS NOT NULL AND valid_to <> DATEADD(DAY, -1, next_from)
) THROW 51002, 'Provider history has a gap or an overlap.', 1;

IF EXISTS (SELECT provider_code FROM dw.dim_provider GROUP BY provider_code HAVING SUM(is_current) <> 1)
    THROW 51003, 'A provider does not have exactly one current row.', 1;

-- Moving North Middlesex and Sidcup under other trusts shouldn't change the monthly totals.
IF EXISTS (
    SELECT 1
    FROM (SELECT month_key, SUM(attendances) a, SUM(over_4h) o, SUM(waits_over_12h) w FROM report.trust_month GROUP BY month_key) t
    JOIN (SELECT month_key, SUM(attendances) a, SUM(over_4h) o, SUM(waits_over_12h) w FROM report.like_for_like GROUP BY month_key) l
      ON l.month_key = t.month_key
    WHERE t.a <> l.a OR t.o <> l.o OR t.w <> l.w
) THROW 51004, 'Like-for-like totals do not match the published totals.', 1;

-- Added up by hand from the October 2026 file: (28795+583+16704+181+5+177) = 46445 attendances for the Royal Free.
IF (SELECT attendances FROM report.trust_month WHERE provider_code = 'RAL' AND month_key = 202610) <> 46445
    THROW 51005, 'October 2026 attendances are wrong.', 1;

-- The two four-hour figures in the README, April to November.
IF NOT EXISTS (SELECT 1 FROM report.yearly_waits WHERE group_code = 'RAL' AND financial_year = '2024/25' AND within_4h_pct = 70.9)
    THROW 51009, 'The Royal Free four-hour figure for 2024 is not 70.9.', 1;
IF NOT EXISTS (SELECT 1 FROM report.yearly_waits WHERE group_code = 'RAL' AND financial_year = '2026/27' AND within_4h_pct = 80.3)
    THROW 51010, 'The Royal Free four-hour figure for 2026 is not 80.3.', 1;

-- Load a file that is already in.
DECLARE @files INT = (SELECT COUNT(*) FROM dw.load_file), @rows INT = (SELECT COUNT(*) FROM dw.fact_department);
EXEC dw.load_month '2026-10-01', 2, '$(DataFolder)/latest/2026-10.csv';
IF @files <> (SELECT COUNT(*) FROM dw.load_file) OR @rows <> (SELECT COUNT(*) FROM dw.fact_department)
    THROW 51006, 'Loading the same file twice added rows.', 1;

-- This file has a wrong total row. It should be refused and leave no rows behind.
DECLARE @providers INT = (SELECT COUNT(*) FROM dw.dim_provider);
EXEC dw.load_month '2027-01-01', 1, '$(DataFolder)/../tests/files/wrong-total.csv';
IF NOT EXISTS (SELECT 1 FROM dw.load_file WHERE month_key = 202701 AND status = 'rejected' AND message LIKE 'attendances add up to%')
    THROW 51007, 'The broken file was not refused.', 1;
IF @rows <> (SELECT COUNT(*) FROM dw.fact_department) OR @providers <> (SELECT COUNT(*) FROM dw.dim_provider)
    THROW 51008, 'The refused file left rows behind.', 1;
DELETE dw.load_file WHERE month_key = 202701;

PRINT 'All checks passed.';
GO
