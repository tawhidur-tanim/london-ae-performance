USE LondonAE;
GO
CREATE OR ALTER PROCEDURE dw.load_month @month DATE, @version TINYINT, @path NVARCHAR(400)
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    DECLARE @month_key INT = YEAR(@month) * 100 + MONTH(@month), @file_key INT, @problem VARCHAR(1000), @sql NVARCHAR(MAX);

    IF EXISTS (SELECT 1 FROM dw.load_file WHERE month_key = @month_key AND version = @version AND status = 'loaded')
        RETURN;

    BEGIN TRY
        BEGIN TRANSACTION;

        TRUNCATE TABLE staging.monthly_file;
        SET @sql = N'BULK INSERT staging.monthly_file FROM ' + '''' + REPLACE(@path, '''', '''''') + ''''
                 + N' WITH (FORMAT = ''CSV'', FIRSTROW = 2, ROWTERMINATOR = ''0x0a'', TABLOCK);';
        EXEC sys.sp_executesql @sql;

        UPDATE staging.monthly_file
        SET org_code = UPPER(TRIM(org_code)), org_name = TRIM(org_name), parent_org = TRIM(parent_org),
            other_emergency_admissions = REPLACE(other_emergency_admissions, CHAR(13), '');

        -- The file has its own TOTAL row, so check the trusts add up to it.
        WITH total AS (SELECT * FROM staging.monthly_file WHERE org_code = 'TOTAL'),
        trusts AS (
            SELECT COUNT(*) AS row_count, COUNT(DISTINCT org_code) AS codes, MIN(period) AS first_period, MAX(period) AS last_period,
                   SUM(attendances_type1 + attendances_type2 + attendances_other + booked_type1 + booked_type2 + booked_other) AS attendances,
                   SUM(over_4h_type1 + over_4h_type2 + over_4h_other + booked_over_4h_type1 + booked_over_4h_type2 + booked_over_4h_other) AS over_4h,
                   SUM(waits_4_to_12h) AS waits_4_to_12h, SUM(waits_over_12h) AS waits_over_12h,
                   SUM(admissions_type1 + admissions_type2 + admissions_other + CAST(other_emergency_admissions AS INT)) AS admissions
            FROM staging.monthly_file WHERE org_code <> 'TOTAL'
        )
        SELECT @problem = CONCAT_WS('; ',
            CASE WHEN (SELECT COUNT(*) FROM total) <> 1 THEN 'no single TOTAL row' END,
            CASE WHEN s.row_count <> s.codes THEN 'same trust listed twice' END,
            CASE WHEN s.first_period <> s.last_period
                   OR s.first_period <> UPPER(FORMAT(@month, '"MSitAE-"MMMM-yyyy', 'en-GB')) THEN 'wrong month: ' + s.first_period END,
            CASE WHEN s.attendances <> t.attendances_type1 + t.attendances_type2 + t.attendances_other + t.booked_type1 + t.booked_type2 + t.booked_other
                 THEN CONCAT('attendances add up to ', s.attendances, ', not the total row') END,
            CASE WHEN s.over_4h <> t.over_4h_type1 + t.over_4h_type2 + t.over_4h_other + t.booked_over_4h_type1 + t.booked_over_4h_type2 + t.booked_over_4h_other
                 THEN CONCAT('waits over 4 hours add up to ', s.over_4h, ', not the total row') END,
            CASE WHEN s.waits_4_to_12h <> t.waits_4_to_12h OR s.waits_over_12h <> t.waits_over_12h THEN 'waits for a bed do not match the total row' END,
            CASE WHEN s.admissions <> t.admissions_type1 + t.admissions_type2 + t.admissions_other + CAST(t.other_emergency_admissions AS INT)
                 THEN 'admissions do not match the total row' END)
        FROM trusts s LEFT JOIN total t ON 1 = 1;

        IF @problem <> '' THROW 50001, @problem, 1;

        DELETE staging.monthly_file WHERE org_code = 'TOTAL';

        -- If the name or region changed, end the old row here. The insert below adds the new one.
        UPDATE p
        SET valid_to = DATEADD(DAY, -1, @month)
        FROM dw.dim_provider p
        JOIN staging.monthly_file s ON s.org_code = p.provider_code
        WHERE p.is_current = 1 AND p.valid_from < @month
          AND (p.provider_name <> s.org_name OR p.region <> REPLACE(s.parent_org, 'NHS ENGLAND ', ''));

        INSERT dw.dim_provider (provider_code, provider_name, region, valid_from)
        SELECT s.org_code, s.org_name, REPLACE(s.parent_org, 'NHS ENGLAND ', ''), @month
        FROM staging.monthly_file s
        WHERE NOT EXISTS (SELECT 1 FROM dw.dim_provider p WHERE p.provider_code = s.org_code AND p.is_current = 1);

        INSERT dw.load_file (month_key, version, file_path, status, rows_loaded)
        SELECT @month_key, @version, @path, 'loaded', COUNT(*) FROM staging.monthly_file;
        SET @file_key = SCOPE_IDENTITY();

        INSERT dw.fact_department (file_key, provider_key, department_key, month_key, attendances, booked_attendances,
                                   over_4h, booked_over_4h, emergency_admissions)
        SELECT @file_key, p.provider_key, d.department_key, @month_key, d.attendances, d.booked, d.over_4h, d.booked_over_4h, d.admissions
        FROM staging.monthly_file s
        JOIN dw.dim_provider p ON p.provider_code = s.org_code AND @month BETWEEN p.valid_from AND p.valid_to
        CROSS APPLY (VALUES
            (1, s.attendances_type1, s.booked_type1, s.over_4h_type1, s.booked_over_4h_type1, s.admissions_type1),
            (2, s.attendances_type2, s.booked_type2, s.over_4h_type2, s.booked_over_4h_type2, s.admissions_type2),
            (3, s.attendances_other, s.booked_other, s.over_4h_other, s.booked_over_4h_other, s.admissions_other)
        ) d (department_key, attendances, booked, over_4h, booked_over_4h, admissions);

        INSERT dw.fact_provider (file_key, provider_key, month_key, waits_4_to_12h, waits_over_12h, other_emergency_admissions)
        SELECT @file_key, p.provider_key, @month_key, s.waits_4_to_12h, s.waits_over_12h, s.other_emergency_admissions
        FROM staging.monthly_file s
        JOIN dw.dim_provider p ON p.provider_code = s.org_code AND @month BETWEEN p.valid_from AND p.valid_to;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        -- Has to come after the rollback or the log row would be lost too.
        INSERT dw.load_file (month_key, version, file_path, status, message)
        VALUES (@month_key, @version, @path, 'rejected', ERROR_MESSAGE());
    END CATCH
END
GO
