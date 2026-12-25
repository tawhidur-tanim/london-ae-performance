use LondonAE;
go
drop table if exists dw.fact_department, dw.fact_provider, dw.provider_successor, dw.load_file,
                     dw.dim_provider, dw.dim_department, dw.dim_month;
drop table if exists staging.monthly_file;
go
-- Same column order as the NHS England file.
-- The last column is text because some files end lines with CRLF, which leaves a stray CR on it.
create table staging.monthly_file (
    period                      varchar(40)  not null,
    org_code                    varchar(20)  not null,
    parent_org                  varchar(100) not null,
    org_name                    varchar(200) not null,
    attendances_type1           int not null,
    attendances_type2           int not null,
    attendances_other           int not null,
    booked_type1                int not null,
    booked_type2                int not null,
    booked_other                int not null,
    over_4h_type1               int not null,
    over_4h_type2               int not null,
    over_4h_other               int not null,
    booked_over_4h_type1        int not null,
    booked_over_4h_type2        int not null,
    booked_over_4h_other        int not null,
    waits_4_to_12h              int not null,
    waits_over_12h              int not null,
    admissions_type1            int not null,
    admissions_type2            int not null,
    admissions_other            int not null,
    other_emergency_admissions  varchar(20) not null
);

create table dw.dim_month (
    month_key       int          not null constraint pk_dim_month primary key,  -- yyyymm
    month_start     date         not null constraint uq_dim_month unique,
    month_name      varchar(8)   not null,
    financial_year  char(7)      not null,
    days_in_month   tinyint      not null
);

create table dw.dim_department (
    department_key   tinyint     not null constraint pk_dim_department primary key,
    department_name  varchar(40) not null
);

-- New row when a trust's name or region changes.
create table dw.dim_provider (
    provider_key   int identity  not null constraint pk_dim_provider primary key,
    provider_code  varchar(10)   not null,
    provider_name  varchar(200)  not null,
    region         varchar(60)   not null,
    valid_from     date          not null,
    valid_to       date          not null constraint df_provider_to default '9999-12-31',
    is_current     as case when valid_to = '9999-12-31' then 1 else 0 end,
    constraint uq_provider unique (provider_code, valid_from),
    constraint ck_provider_dates check (valid_from <= valid_to)
);
create unique index ux_provider_current on dw.dim_provider (provider_code) where valid_to = '9999-12-31';

-- Trusts and centres now counted under another trust. The files don't say this, so the rows are typed in below.
create table dw.provider_successor (
    provider_code   varchar(10) not null constraint pk_successor primary key,
    successor_code  varchar(10) not null,
    merged_on       date        not null
);

create table dw.load_file (
    file_key     int identity  not null constraint pk_load_file primary key,
    month_key    int           not null constraint fk_file_month references dw.dim_month,
    version      tinyint       not null,   -- 1 = first published, 2 = latest available
    file_path    nvarchar(400) not null,
    status       varchar(10)   not null,
    message      varchar(1000) null,
    rows_loaded  int           null,
    loaded_at    datetime2(0)  not null constraint df_loaded_at default sysdatetime()
);
create unique index ux_file_loaded on dw.load_file (month_key, version) where status = 'loaded';

create table dw.fact_department (
    file_key              int     not null constraint fk_dept_file references dw.load_file,
    provider_key          int     not null constraint fk_dept_provider references dw.dim_provider,
    department_key        tinyint not null constraint fk_dept_department references dw.dim_department,
    month_key             int     not null constraint fk_dept_month references dw.dim_month,
    attendances           int     not null,
    booked_attendances    int     not null,
    over_4h               int     not null,
    booked_over_4h        int     not null,
    emergency_admissions  int     not null,
    constraint pk_fact_department primary key (month_key, provider_key, department_key, file_key),
    constraint ck_over_4h check (over_4h <= attendances and booked_over_4h <= booked_attendances)
);

-- Waits for a bed are only published for the whole trust.
create table dw.fact_provider (
    file_key                    int not null constraint fk_prov_file references dw.load_file,
    provider_key                int not null constraint fk_prov_provider references dw.dim_provider,
    month_key                   int not null constraint fk_prov_month references dw.dim_month,
    waits_4_to_12h              int not null,
    waits_over_12h              int not null,
    other_emergency_admissions  int not null,
    constraint pk_fact_provider primary key (month_key, provider_key, file_key)
);
go
insert dw.dim_department values (1, 'Type 1 (major A&E)'), (2, 'Type 2 (single specialty)'), (3, 'Other (UTC, minor injuries)');

insert dw.dim_month
select year(m) * 100 + month(m), m, format(m, 'MMM yyyy', 'en-GB'),
       concat(year(dateadd(month, -3, m)), '/', right(year(dateadd(month, 9, m)), 2)),
       day(eomonth(m))
from (select top (48) row_number() over (order by object_id) - 1 as value from sys.all_objects) s
cross apply (select dateadd(month, s.value, cast('2024-04-01' as date))) d(m);

insert dw.provider_successor values
('RAP', 'RAL', '2025-01-01'),     -- North Middlesex joined the Royal Free
('Y02147', 'RJ2', '2025-10-01');  -- Sidcup urgent care centre, inferred from the attendances
go
