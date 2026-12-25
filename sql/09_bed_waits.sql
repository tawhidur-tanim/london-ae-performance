-- April to November only. 2026 stops at November, and winter is busier, so full years wouldn't compare fairly.
USE LondonAE;
GO
CREATE OR ALTER VIEW report.yearly_waits AS
SELECT m.financial_year, l.group_code,
       SUM(l.attendances) AS attendances,
       CAST(100 - 100.0 * SUM(l.over_4h) / SUM(l.attendances) AS DECIMAL(5,1)) AS within_4h_pct,
       SUM(l.admissions_from_ae) AS admissions_from_ae,
       SUM(l.waits_over_12h) AS waits_over_12h,
       CAST(100.0 * SUM(l.waits_over_12h) / NULLIF(SUM(l.admissions_from_ae), 0) AS DECIMAL(5,1)) AS over_12h_pct_of_admissions,
       -- Doesn't use admissions, in case the way they are recorded changed.
       CAST(100.0 * SUM(l.waits_over_12h) / SUM(l.attendances) AS DECIMAL(5,1)) AS over_12h_pct_of_attendances
FROM report.like_for_like l
JOIN dw.dim_month m ON m.month_key = l.month_key
WHERE MONTH(l.month_start) BETWEEN 4 AND 11
GROUP BY m.financial_year, l.group_code;
GO
SELECT * FROM report.yearly_waits WHERE group_code = 'RAL' ORDER BY financial_year;

SELECT m.financial_year,
       CAST(100 - 100.0 * SUM(t.over_4h) / SUM(t.attendances) AS DECIMAL(5,1)) AS within_4h_pct,
       SUM(t.waits_over_12h) AS waits_over_12h,
       CAST(100.0 * SUM(t.waits_over_12h) / SUM(t.admissions_from_ae) AS DECIMAL(5,1)) AS over_12h_pct_of_admissions,
       CAST(100.0 * SUM(t.waits_over_12h) / SUM(t.attendances) AS DECIMAL(5,1)) AS over_12h_pct_of_attendances
FROM report.trust_month t
JOIN dw.dim_month m ON m.month_key = t.month_key
WHERE MONTH(t.month_start) BETWEEN 4 AND 11
GROUP BY m.financial_year ORDER BY m.financial_year;
GO
