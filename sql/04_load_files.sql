use LondonAE;
go
set nocount on;
declare @month date, @version tinyint, @path nvarchar(400);

declare files cursor local fast_forward for
select m.month_start, v.version, concat(N'$(DataFolder)/', v.folder, '/', format(m.month_start, 'yyyy-MM'), '.csv')
from dw.dim_month m
cross join (values (1, 'first-published'), (2, 'latest')) v (version, folder)
cross apply sys.dm_os_file_exists(concat(N'$(DataFolder)/', v.folder, '/', format(m.month_start, 'yyyy-MM'), '.csv')) f
where f.file_exists = 1
order by m.month_start, v.version;

open files;
fetch next from files into @month, @version, @path;
while @@fetch_status = 0
begin
    exec dw.load_month @month, @version, @path;
    fetch next from files into @month, @version, @path;
end

select status, count(*) as files, sum(rows_loaded) as trust_rows from dw.load_file group by status;
select file_path, message from dw.load_file where status = 'rejected';
go
