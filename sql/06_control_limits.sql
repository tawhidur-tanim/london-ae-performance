-- XmR control chart. The limits come from the first 12 months, so later months are judged against them.
USE LondonAE;
GO
CREATE OR ALTER FUNCTION report.control_chart (@group_code VARCHAR(10), @baseline_from DATE, @baseline_to DATE)
RETURNS TABLE AS RETURN
WITH monthly AS (
    SELECT month_start, within_4h_pct,
           ABS(within_4h_pct - LAG(within_4h_pct) OVER (ORDER BY month_start)) AS moving_range,
           ROW_NUMBER() OVER (ORDER BY month_start) AS n
    FROM report.like_for_like
    WHERE group_code = @group_code
),
baseline AS (
    SELECT AVG(within_4h_pct) AS centre,
           2.66 * AVG(CASE WHEN month_start > @baseline_from THEN moving_range END) AS spread
    FROM monthly
    WHERE month_start BETWEEN @baseline_from AND @baseline_to
),
placed AS (
    SELECT m.*, b.centre, b.centre - b.spread AS lower_limit, b.centre + b.spread AS upper_limit,
           SIGN(m.within_4h_pct - b.centre) AS side
    FROM monthly m CROSS JOIN baseline b
),
-- Months in a row on one side of the centre line share the same run_id.
runs AS (
    SELECT *, n - ROW_NUMBER() OVER (PARTITION BY side ORDER BY month_start) AS run_id FROM placed
),
counted AS (
    SELECT *, COUNT(*) OVER (PARTITION BY side, run_id) AS run_length FROM runs
)
SELECT month_start, within_4h_pct,
       CAST(centre AS DECIMAL(5,2)) AS centre,
       CAST(lower_limit AS DECIMAL(5,2)) AS lower_limit,
       CAST(upper_limit AS DECIMAL(5,2)) AS upper_limit,
       run_length,
       CASE WHEN within_4h_pct > upper_limit THEN 'better: above the upper limit'
            WHEN within_4h_pct < lower_limit THEN 'worse: below the lower limit'
            WHEN run_length >= 7 AND side = 1 THEN 'better: 7 or more months above the centre'
            WHEN run_length >= 7 AND side = -1 THEN 'worse: 7 or more months below the centre'
            ELSE 'normal variation' END AS reading
FROM counted;
GO
SELECT * FROM report.control_chart('RAL', '2024-04-01', '2025-03-01') ORDER BY month_start;
GO
