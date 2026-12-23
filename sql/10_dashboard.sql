-- The figures behind the web page and the Power BI report, so both show the same figures.
USE LondonAE;
GO
CREATE OR ALTER VIEW report.dashboard_trust AS
SELECT r.group_code AS trust_code, ISNULL(n.short_name, r.provider_name) AS trust
FROM report.london_ranking r
LEFT JOIN (VALUES
    ('RF4', 'Barking, Havering and Redbridge'), ('R1H', 'Barts Health'), ('RQM', 'Chelsea and Westminster'),
    ('RJ6', 'Croydon'), ('RVR', 'Epsom and St Helier'), ('RJ1', 'Guy''s and St Thomas'''), ('RQX', 'Homerton'),
    ('RYJ', 'Imperial College'), ('RJZ', 'King''s College Hospital'), ('RAX', 'Kingston and Richmond'),
    ('RJ2', 'Lewisham and Greenwich'), ('R1K', 'London North West'), ('RAL', 'Royal Free London'), ('RJ7', 'St George''s'),
    ('RAS', 'Hillingdon'), ('RRV', 'University College London'), ('RKE', 'Whittington Health')
) n (trust_code, short_name) ON n.trust_code = r.group_code
WHERE r.month_start = (SELECT MAX(month_start) FROM report.london_ranking);
GO
CREATE OR ALTER VIEW report.dashboard_calendar AS
SELECT month_start, month_name, financial_year,
       CAST(CASE WHEN MONTH(month_start) BETWEEN 4 AND 11 THEN 1 ELSE 0 END AS BIT) AS is_april_to_november
FROM dw.dim_month
WHERE month_start <= (SELECT MAX(month_start) FROM report.like_for_like);
GO
-- Saved as a table, because working out the limits for every trust each time is slow.
DROP TABLE IF EXISTS report.dashboard_trust_month;
SELECT d.trust_code, l.month_start, l.attendances, l.over_4h, l.waits_over_12h, l.admissions_from_ae,
       c.centre, c.lower_limit, c.upper_limit, c.reading, r.london_rank,
       t.attendances AS attendances_as_published, t.over_4h AS over_4h_as_published
INTO report.dashboard_trust_month
FROM report.dashboard_trust d
CROSS APPLY report.control_chart(d.trust_code, '2024-04-01', '2025-03-01') c
JOIN report.like_for_like l ON l.group_code = d.trust_code AND l.month_start = c.month_start
JOIN report.london_ranking r ON r.group_code = d.trust_code AND r.month_start = c.month_start
JOIN report.trust_month t ON t.provider_code = d.trust_code AND t.month_start = c.month_start;
GO
CREATE OR ALTER PROCEDURE report.dashboard_json AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @json NVARCHAR(MAX) = (
        SELECT
            (SELECT CONVERT(CHAR(7), MAX(month_start), 126) FROM report.dashboard_calendar) AS latest_month,
            JSON_QUERY((
                SELECT d.trust_code AS code, d.trust AS name,
                    JSON_QUERY((
                        SELECT CONVERT(CHAR(7), m.month_start, 126) AS month,
                               CAST(100 - 100.0 * m.over_4h / m.attendances AS DECIMAL(7,4)) AS within_4h_pct,
                               CAST(100 - 100.0 * m.over_4h_as_published / m.attendances_as_published AS DECIMAL(7,4)) AS as_published,
                               m.centre, m.lower_limit, m.upper_limit, m.reading, m.london_rank,
                               CAST(100.0 * m.waits_over_12h / NULLIF(m.admissions_from_ae, 0) AS DECIMAL(7,4)) AS waits_12h_per_100
                        FROM report.dashboard_trust_month m WHERE m.trust_code = d.trust_code
                        ORDER BY m.month_start FOR JSON PATH
                    )) AS months,
                    JSON_QUERY((
                        SELECT c.financial_year AS year, SUM(m.attendances) AS attendances,
                               CAST(100 - 100.0 * SUM(m.over_4h) / SUM(m.attendances) AS DECIMAL(7,4)) AS within_4h_pct,
                               SUM(m.waits_over_12h) AS waits_over_12h,
                               CAST(100.0 * SUM(m.waits_over_12h) / NULLIF(SUM(m.admissions_from_ae), 0) AS DECIMAL(7,4)) AS waits_12h_per_100
                        FROM report.dashboard_trust_month m
                        JOIN report.dashboard_calendar c ON c.month_start = m.month_start AND c.is_april_to_november = 1
                        WHERE m.trust_code = d.trust_code
                        GROUP BY c.financial_year ORDER BY c.financial_year FOR JSON PATH
                    )) AS april_to_november
                FROM report.dashboard_trust d ORDER BY d.trust FOR JSON PATH
            )) AS trusts
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );
    SELECT @json AS dashboard;
END;
GO
