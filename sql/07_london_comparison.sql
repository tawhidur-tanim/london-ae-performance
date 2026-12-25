-- Only London trusts with a major A&E (type 1). Mergers are already adjusted for in like_for_like.
USE LondonAE;
GO
CREATE OR ALTER VIEW report.london_ranking AS
WITH london AS (
    SELECT l.*, p.provider_name
    FROM report.like_for_like l
    JOIN dw.dim_provider p ON p.provider_code = l.group_code AND p.is_current = 1
    WHERE p.region = 'LONDON' AND l.type1_attendances > 0
)
SELECT month_start, group_code, provider_name, attendances, within_4h_pct,
       RANK() OVER (PARTITION BY month_start ORDER BY within_4h_pct DESC) AS london_rank,
       COUNT(*) OVER (PARTITION BY month_start) AS trusts,
       within_4h_pct - LAG(within_4h_pct, 12) OVER (PARTITION BY group_code ORDER BY month_start) AS change_on_year,
       CASE WHEN COUNT(*) OVER (PARTITION BY group_code ORDER BY month_start ROWS 11 PRECEDING) = 12
            THEN CAST(100 - 100.0 * SUM(over_4h) OVER (PARTITION BY group_code ORDER BY month_start ROWS 11 PRECEDING)
                           / SUM(attendances) OVER (PARTITION BY group_code ORDER BY month_start ROWS 11 PRECEDING) AS DECIMAL(5,2)) END AS last_12_months_pct
FROM london;
GO
SELECT * FROM report.london_ranking WHERE month_start = (SELECT MAX(month_start) FROM report.london_ranking) ORDER BY london_rank;

SELECT month_start, london_rank, trusts, within_4h_pct, change_on_year FROM report.london_ranking WHERE group_code = 'RAL' ORDER BY month_start;
GO
