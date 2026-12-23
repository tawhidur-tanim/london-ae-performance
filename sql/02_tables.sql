USE LondonAE;
GO
DROP TABLE IF EXISTS dw.fact_department, dw.fact_provider, dw.provider_successor, dw.load_file,
                     dw.dim_provider, dw.dim_department, dw.dim_month;
DROP TABLE IF EXISTS staging.monthly_file;
GO
-- One monthly file at a time, in the column order NHS England publishes.
-- The last column is text because some files end lines with CRLF and some with LF.
CREATE TABLE staging.monthly_file (
    period                      VARCHAR(40)  NOT NULL,
    org_code                    VARCHAR(20)  NOT NULL,
    parent_org                  VARCHAR(100) NOT NULL,
    org_name                    VARCHAR(200) NOT NULL,
    attendances_type1           INT NOT NULL,
    attendances_type2           INT NOT NULL,
    attendances_other           INT NOT NULL,
    booked_type1                INT NOT NULL,
    booked_type2                INT NOT NULL,
    booked_other                INT NOT NULL,
    over_4h_type1               INT NOT NULL,
    over_4h_type2               INT NOT NULL,
    over_4h_other               INT NOT NULL,
    booked_over_4h_type1        INT NOT NULL,
    booked_over_4h_type2        INT NOT NULL,
    booked_over_4h_other        INT NOT NULL,
    waits_4_to_12h              INT NOT NULL,
    waits_over_12h              INT NOT NULL,
    admissions_type1            INT NOT NULL,
    admissions_type2            INT NOT NULL,
    admissions_other            INT NOT NULL,
    other_emergency_admissions  VARCHAR(20) NOT NULL
);

CREATE TABLE dw.dim_month (
    month_key       INT          NOT NULL CONSTRAINT pk_dim_month PRIMARY KEY,  -- yyyymm
    month_start     DATE         NOT NULL CONSTRAINT uq_dim_month UNIQUE,
    month_name      VARCHAR(8)   NOT NULL,
    financial_year  CHAR(7)      NOT NULL,
    days_in_month   TINYINT      NOT NULL
);

CREATE TABLE dw.dim_department (
    department_key   TINYINT     NOT NULL CONSTRAINT pk_dim_department PRIMARY KEY,
    department_name  VARCHAR(40) NOT NULL
);

-- A new row each time a trust changes its name or region.
CREATE TABLE dw.dim_provider (
    provider_key   INT IDENTITY  NOT NULL CONSTRAINT pk_dim_provider PRIMARY KEY,
    provider_code  VARCHAR(10)   NOT NULL,
    provider_name  VARCHAR(200)  NOT NULL,
    region         VARCHAR(60)   NOT NULL,
    valid_from     DATE          NOT NULL,
    valid_to       DATE          NOT NULL CONSTRAINT df_provider_to DEFAULT '9999-12-31',
    is_current     AS CASE WHEN valid_to = '9999-12-31' THEN 1 ELSE 0 END,
    CONSTRAINT uq_provider UNIQUE (provider_code, valid_from),
    CONSTRAINT ck_provider_dates CHECK (valid_from <= valid_to)
);
CREATE UNIQUE INDEX ux_provider_current ON dw.dim_provider (provider_code) WHERE valid_to = '9999-12-31';

-- Trusts that joined another trust. Typed in by hand from the trusts' own announcements.
CREATE TABLE dw.provider_successor (
    provider_code   VARCHAR(10) NOT NULL CONSTRAINT pk_successor PRIMARY KEY,
    successor_code  VARCHAR(10) NOT NULL,
    merged_on       DATE        NOT NULL
);

CREATE TABLE dw.load_file (
    file_key     INT IDENTITY  NOT NULL CONSTRAINT pk_load_file PRIMARY KEY,
    month_key    INT           NOT NULL CONSTRAINT fk_file_month REFERENCES dw.dim_month,
    version      TINYINT       NOT NULL,   -- 1 = first published, 2 = latest available
    file_path    NVARCHAR(400) NOT NULL,
    status       VARCHAR(10)   NOT NULL,
    message      VARCHAR(1000) NULL,
    rows_loaded  INT           NULL,
    loaded_at    DATETIME2(0)  NOT NULL CONSTRAINT df_loaded_at DEFAULT SYSDATETIME()
);
CREATE UNIQUE INDEX ux_file_loaded ON dw.load_file (month_key, version) WHERE status = 'loaded';

CREATE TABLE dw.fact_department (
    file_key              INT     NOT NULL CONSTRAINT fk_dept_file REFERENCES dw.load_file,
    provider_key          INT     NOT NULL CONSTRAINT fk_dept_provider REFERENCES dw.dim_provider,
    department_key        TINYINT NOT NULL CONSTRAINT fk_dept_department REFERENCES dw.dim_department,
    month_key             INT     NOT NULL CONSTRAINT fk_dept_month REFERENCES dw.dim_month,
    attendances           INT     NOT NULL,
    booked_attendances    INT     NOT NULL,
    over_4h               INT     NOT NULL,
    booked_over_4h        INT     NOT NULL,
    emergency_admissions  INT     NOT NULL,
    CONSTRAINT pk_fact_department PRIMARY KEY (month_key, provider_key, department_key, file_key),
    CONSTRAINT ck_over_4h CHECK (over_4h <= attendances AND booked_over_4h <= booked_attendances)
);

-- The waits for a bed are only published for the whole trust, not by department type.
CREATE TABLE dw.fact_provider (
    file_key                    INT NOT NULL CONSTRAINT fk_prov_file REFERENCES dw.load_file,
    provider_key                INT NOT NULL CONSTRAINT fk_prov_provider REFERENCES dw.dim_provider,
    month_key                   INT NOT NULL CONSTRAINT fk_prov_month REFERENCES dw.dim_month,
    waits_4_to_12h              INT NOT NULL,
    waits_over_12h              INT NOT NULL,
    other_emergency_admissions  INT NOT NULL,
    CONSTRAINT pk_fact_provider PRIMARY KEY (month_key, provider_key, file_key)
);
GO
INSERT dw.dim_department VALUES (1, 'Type 1 (major A&E)'), (2, 'Type 2 (single specialty)'), (3, 'Other (UTC, minor injuries)');

INSERT dw.dim_month
SELECT YEAR(m) * 100 + MONTH(m), m, FORMAT(m, 'MMM yyyy', 'en-GB'),
       CONCAT(YEAR(DATEADD(MONTH, -3, m)), '/', RIGHT(YEAR(DATEADD(MONTH, 9, m)), 2)),
       DAY(EOMONTH(m))
FROM (SELECT TOP (48) ROW_NUMBER() OVER (ORDER BY object_id) - 1 AS value FROM sys.all_objects) s
CROSS APPLY (SELECT DATEADD(MONTH, s.value, CAST('2024-04-01' AS DATE))) d(m);

INSERT dw.provider_successor VALUES
('RAP', 'RAL', '2025-01-01'),     -- North Middlesex joined the Royal Free
('Y02147', 'RJ2', '2025-10-01');  -- Sidcup urgent care centre. It stops reporting as Lewisham and Greenwich gains the same number of patients
GO
