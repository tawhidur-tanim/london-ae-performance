USE LondonAE;
GO
-- One row per trust and month, from the newest version of each file.
CREATE OR ALTER VIEW report.trust_month AS
WITH newest AS (
    SELECT month_key, MAX(version) AS version FROM dw.load_file WHERE status = 'loaded' GROUP BY month_key
),
departments AS (
    SELECT f.file_key, f.provider_key, f.month_key,
           SUM(f.attendances + f.booked_attendances) AS attendances,
           SUM(f.over_4h + f.booked_over_4h) AS over_4h,
           SUM(CASE WHEN f.department_key = 1 THEN f.attendances + f.booked_attendances ELSE 0 END) AS type1_attendances,
           SUM(CASE WHEN f.department_key = 1 THEN f.over_4h + f.booked_over_4h ELSE 0 END) AS type1_over_4h,
           SUM(f.emergency_admissions) AS admissions_from_ae
    FROM dw.fact_department f
    GROUP BY f.file_key, f.provider_key, f.month_key
)
SELECT m.month_start, m.month_key, p.provider_code, p.provider_name, p.region,
       d.attendances, d.over_4h, d.type1_attendances, d.type1_over_4h, d.admissions_from_ae,
       b.waits_4_to_12h, b.waits_over_12h
FROM newest n
JOIN dw.load_file l ON l.month_key = n.month_key AND l.version = n.version AND l.status = 'loaded'
JOIN departments d ON d.file_key = l.file_key
JOIN dw.fact_provider b ON b.file_key = d.file_key AND b.provider_key = d.provider_key AND b.month_key = d.month_key
JOIN dw.dim_provider p ON p.provider_key = d.provider_key
JOIN dw.dim_month m ON m.month_key = d.month_key;
GO
-- Same figures, but a trust that merged later is counted under the one it joined from the start.
CREATE OR ALTER VIEW report.like_for_like AS
SELECT t.month_start, t.month_key, g.group_code,
       SUM(t.attendances) AS attendances, SUM(t.over_4h) AS over_4h,
       SUM(t.type1_attendances) AS type1_attendances, SUM(t.type1_over_4h) AS type1_over_4h,
       SUM(t.waits_over_12h) AS waits_over_12h, SUM(t.admissions_from_ae) AS admissions_from_ae,
       CAST(100 - 100.0 * SUM(t.over_4h) / NULLIF(SUM(t.attendances), 0) AS DECIMAL(5,2)) AS within_4h_pct
FROM report.trust_month t
LEFT JOIN dw.provider_successor s ON s.provider_code = t.provider_code
CROSS APPLY (SELECT ISNULL(s.successor_code, t.provider_code)) g(group_code)
GROUP BY t.month_start, t.month_key, g.group_code;
GO
-- Royal Free around the merger month, published and adjusted.
SELECT l.month_start,
       CAST(100 - 100.0 * t.over_4h / t.attendances AS DECIMAL(5,1)) AS as_published,
       CAST(l.within_4h_pct AS DECIMAL(5,1)) AS like_for_like,
       t.attendances AS attendances_published, l.attendances AS attendances_like_for_like
FROM report.like_for_like l
JOIN report.trust_month t ON t.month_key = l.month_key AND t.provider_code = l.group_code
WHERE l.group_code = 'RAL' AND l.month_start BETWEEN '2024-10-01' AND '2025-03-01'
ORDER BY l.month_start;
GO
