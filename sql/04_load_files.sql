USE LondonAE;
GO
SET NOCOUNT ON;
DECLARE @month DATE, @version TINYINT, @path NVARCHAR(400);

DECLARE files CURSOR LOCAL FAST_FORWARD FOR
SELECT m.month_start, v.version, CONCAT('$(DataFolder)/', v.folder, '/', FORMAT(m.month_start, 'yyyy-MM'), '.csv')
FROM dw.dim_month m
CROSS JOIN (VALUES (1, 'first-published'), (2, 'latest')) v (version, folder)
CROSS APPLY sys.dm_os_file_exists(CONCAT('$(DataFolder)/', v.folder, '/', FORMAT(m.month_start, 'yyyy-MM'), '.csv')) f
WHERE f.file_exists = 1
ORDER BY m.month_start, v.version;

OPEN files;
FETCH NEXT FROM files INTO @month, @version, @path;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC dw.load_month @month, @version, @path;
    FETCH NEXT FROM files INTO @month, @version, @path;
END

SELECT status, COUNT(*) AS files, SUM(rows_loaded) AS trust_rows FROM dw.load_file GROUP BY status;
SELECT file_path, message FROM dw.load_file WHERE status = 'rejected';
GO
