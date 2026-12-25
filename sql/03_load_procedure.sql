use LondonAE;
go
create or alter procedure dw.load_month @month date, @version tinyint, @path nvarchar(400)
as
begin
    set nocount, xact_abort on;
    declare @month_key int = year(@month) * 100 + month(@month), @file_key int, @problem varchar(1000), @sql nvarchar(max);

    if exists (select 1 from dw.load_file where month_key = @month_key and version = @version and status = 'loaded')
        return;

    begin try
        begin transaction;

        truncate table staging.monthly_file;
        set @sql = N'bulk insert staging.monthly_file from ' + '''' + replace(@path, '''', '''''') + ''''
                 + N' with (format = ''CSV'', firstrow = 2, rowterminator = ''0x0a'', tablock);';
        exec sys.sp_executesql @sql;

        update staging.monthly_file
        set org_code = upper(trim(org_code)), org_name = trim(org_name), parent_org = trim(parent_org),
            other_emergency_admissions = replace(other_emergency_admissions, char(13), '');

        -- The file has its own TOTAL row, so check the trusts add up to it.
        with total as (select * from staging.monthly_file where org_code = 'TOTAL'),
        trusts as (
            select count(*) as row_count, count(distinct org_code) as codes, min(period) as first_period, max(period) as last_period,
                   sum(attendances_type1 + attendances_type2 + attendances_other + booked_type1 + booked_type2 + booked_other) as attendances,
                   sum(over_4h_type1 + over_4h_type2 + over_4h_other + booked_over_4h_type1 + booked_over_4h_type2 + booked_over_4h_other) as over_4h,
                   sum(waits_4_to_12h) as waits_4_to_12h, sum(waits_over_12h) as waits_over_12h,
                   sum(admissions_type1 + admissions_type2 + admissions_other + cast(other_emergency_admissions as int)) as admissions
            from staging.monthly_file where org_code <> 'TOTAL'
        )
        select @problem = concat_ws('; ',
            case when (select count(*) from total) <> 1 then 'no single TOTAL row' end,
            case when s.row_count <> s.codes then 'same trust listed twice' end,
            case when s.first_period <> s.last_period
                   or s.first_period <> upper(format(@month, '"MSitAE-"MMMM-yyyy', 'en-GB')) then 'wrong month: ' + s.first_period end,
            case when s.attendances <> t.attendances_type1 + t.attendances_type2 + t.attendances_other + t.booked_type1 + t.booked_type2 + t.booked_other
                 then concat('attendances add up to ', s.attendances, ', not the total row') end,
            case when s.over_4h <> t.over_4h_type1 + t.over_4h_type2 + t.over_4h_other + t.booked_over_4h_type1 + t.booked_over_4h_type2 + t.booked_over_4h_other
                 then concat('waits over 4 hours add up to ', s.over_4h, ', not the total row') end,
            case when s.waits_4_to_12h <> t.waits_4_to_12h or s.waits_over_12h <> t.waits_over_12h then 'waits for a bed do not match the total row' end,
            case when s.admissions <> t.admissions_type1 + t.admissions_type2 + t.admissions_other + cast(t.other_emergency_admissions as int)
                 then 'admissions do not match the total row' end)
        from trusts s left join total t on 1 = 1;

        if @problem <> '' throw 50001, @problem, 1;

        delete staging.monthly_file where org_code = 'TOTAL';

        -- Close the old row if the name or region changed.
        update p
        set valid_to = dateadd(day, -1, @month)
        from dw.dim_provider p
        join staging.monthly_file s on s.org_code = p.provider_code
        where p.is_current = 1 and p.valid_from < @month
          and (p.provider_name <> s.org_name or p.region <> replace(s.parent_org, 'NHS ENGLAND ', ''));

        insert dw.dim_provider (provider_code, provider_name, region, valid_from)
        select s.org_code, s.org_name, replace(s.parent_org, 'NHS ENGLAND ', ''), @month
        from staging.monthly_file s
        where not exists (select 1 from dw.dim_provider p where p.provider_code = s.org_code and p.is_current = 1);

        insert dw.load_file (month_key, version, file_path, status, rows_loaded)
        select @month_key, @version, @path, 'loaded', count(*) from staging.monthly_file;
        set @file_key = scope_identity();

        insert dw.fact_department (file_key, provider_key, department_key, month_key, attendances, booked_attendances,
                                   over_4h, booked_over_4h, emergency_admissions)
        select @file_key, p.provider_key, d.department_key, @month_key, d.attendances, d.booked, d.over_4h, d.booked_over_4h, d.admissions
        from staging.monthly_file s
        join dw.dim_provider p on p.provider_code = s.org_code and @month between p.valid_from and p.valid_to
        cross apply (values
            (1, s.attendances_type1, s.booked_type1, s.over_4h_type1, s.booked_over_4h_type1, s.admissions_type1),
            (2, s.attendances_type2, s.booked_type2, s.over_4h_type2, s.booked_over_4h_type2, s.admissions_type2),
            (3, s.attendances_other, s.booked_other, s.over_4h_other, s.booked_over_4h_other, s.admissions_other)
        ) d (department_key, attendances, booked, over_4h, booked_over_4h, admissions);

        insert dw.fact_provider (file_key, provider_key, month_key, waits_4_to_12h, waits_over_12h, other_emergency_admissions)
        select @file_key, p.provider_key, @month_key, s.waits_4_to_12h, s.waits_over_12h, s.other_emergency_admissions
        from staging.monthly_file s
        join dw.dim_provider p on p.provider_code = s.org_code and @month between p.valid_from and p.valid_to;

        commit;
    end try
    begin catch
        if @@trancount > 0 rollback;
        -- Has to come after the rollback or the log row would be lost too.
        insert dw.load_file (month_key, version, file_path, status, message)
        values (@month_key, @version, @path, 'rejected', error_message());
    end catch
end
go
