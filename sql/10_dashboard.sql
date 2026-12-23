-- Everything the web page shows, as one JSON document. The page only rounds and sorts them.
USE LondonAE;
GO
CREATE OR ALTER VIEW report.dashboard_trust AS
SELECT DISTINCT group_code, provider_name FROM report.london_ranking
WHERE month_start = (SELECT MAX(month_start) FROM report.london_ranking);
GO
CREATE OR ALTER PROCEDURE report.dashboard_json AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @json NVARCHAR(MAX) = (
        SELECT
            (SELECT CONVERT(CHAR(7), MAX(month_start), 126) FROM report.like_for_like) AS latest_month,
            JSON_QUERY((
                SELECT d.group_code AS code, d.provider_name AS name,
                    JSON_QUERY((
                        SELECT CONVERT(CHAR(7), c.month_start, 126) AS month,
                               CAST(100 - 100.0 * l.over_4h / l.attendances AS DECIMAL(7,4)) AS within_4h_pct, c.centre, c.lower_limit, c.upper_limit, c.reading,
                               CAST(100.0 * l.waits_over_12h / NULLIF(l.admissions_from_ae, 0) AS DECIMAL(5,1)) AS waits_12h_per_100,
                               r.london_rank, r.last_12_months_pct,
                               CASE WHEN d.group_code = 'RAL' THEN CAST(100 - 100.0 * t.over_4h / t.attendances AS DECIMAL(7,4)) END AS as_published
                        FROM report.control_chart(d.group_code, '2024-04-01', '2025-03-01') c
                        JOIN report.like_for_like l ON l.group_code = d.group_code AND l.month_start = c.month_start
                        LEFT JOIN report.london_ranking r ON r.group_code = d.group_code AND r.month_start = c.month_start
                        LEFT JOIN report.trust_month t ON t.provider_code = d.group_code AND t.month_start = c.month_start
                        ORDER BY c.month_start FOR JSON PATH
                    )) AS months,
                    JSON_QUERY((
                        SELECT financial_year AS year, attendances, within_4h_pct, waits_over_12h, over_12h_pct_of_admissions AS waits_12h_per_100
                        FROM report.yearly_waits y WHERE y.group_code = d.group_code
                        ORDER BY financial_year FOR JSON PATH
                    )) AS april_to_november
                FROM report.dashboard_trust d ORDER BY d.provider_name FOR JSON PATH
            )) AS trusts
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );
    SELECT @json AS dashboard;
END;
GO
