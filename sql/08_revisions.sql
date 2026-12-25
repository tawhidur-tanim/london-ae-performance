-- Trust months where the latest file differs from the first published one.
USE LondonAE;
GO
CREATE OR ALTER VIEW report.revisions AS
WITH both_versions AS (
    SELECT m.month_start, p.provider_code, p.provider_name, l.version,
           SUM(f.attendances + f.booked_attendances) AS attendances,
           SUM(f.over_4h + f.booked_over_4h) AS over_4h
    FROM dw.fact_department f
    JOIN dw.load_file l ON l.file_key = f.file_key
    JOIN dw.dim_provider p ON p.provider_key = f.provider_key
    JOIN dw.dim_month m ON m.month_key = f.month_key
    GROUP BY m.month_start, p.provider_code, p.provider_name, l.version
)
SELECT a.month_start, a.provider_code, a.provider_name,
       a.attendances AS attendances_first, b.attendances AS attendances_latest,
       a.over_4h AS over_4h_first, b.over_4h AS over_4h_latest,
       CAST(100.0 * a.over_4h / NULLIF(a.attendances, 0) - 100.0 * b.over_4h / NULLIF(b.attendances, 0) AS DECIMAL(6,2)) AS change_in_pct_points
FROM both_versions a
JOIN both_versions b ON b.month_start = a.month_start AND b.provider_code = a.provider_code AND b.version = 2
WHERE a.version = 1 AND (a.attendances <> b.attendances OR a.over_4h <> b.over_4h);
GO
SELECT * FROM report.revisions ORDER BY month_start, provider_code;
GO
