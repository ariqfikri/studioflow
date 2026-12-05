create schema if not exists raw;

create table if not exists raw.rejected_rows (
    source_file        text    not null,
    source_line_number integer not null,
    reason_code        text    not null,
    expected_fields    integer,
    actual_fields      integer,
    raw_line           text,
    primary key (source_file, source_line_number)
);

create table if not exists raw.customers (
    source_file        text    not null,
    source_line_number integer not null,
    customer_id        text,
    customer_name      text,
    country_code       text,
    billing_currency   text,
    signup_date        text,
    is_test_account    text,
    account_status     text,
    primary key (source_file, source_line_number)
);

create table if not exists raw.application_transactions (
    source_file        text    not null,
    source_line_number integer not null,
    transaction_id     text,
    customer_id        text,
    transaction_ts     text,
    transaction_type   text,
    status             text,
    amount             text,
    currency           text,
    provider_reference text,
    ingested_at        text,
    primary key (source_file, source_line_number)
);

create table if not exists raw.manual_adjustments (
    source_file        text    not null,
    source_line_number integer not null,
    source_row_id      text,
    spreadsheet_row    text,
    occurred_at        text,
    customer_id        text,
    adjustment_type    text,
    amount             text,
    currency           text,
    reason             text,
    approval_status    text,
    updated_at         text,
    primary key (source_file, source_line_number)
);

create table if not exists raw.fx_rates (
    source_file        text    not null,
    source_line_number integer not null,
    month_start        text,
    currency           text,
    usd_per_unit       text,
    primary key (source_file, source_line_number)
);

create table if not exists raw.finance_control_totals (
    source_file                       text    not null,
    source_line_number                integer not null,
    month_start                       text,
    application_net_revenue_usd       text,
    manual_net_revenue_usd            text,
    expected_net_revenue_usd          text,
    expected_application_record_count text,
    expected_manual_record_count      text,
    primary key (source_file, source_line_number)
);

create table if not exists raw.capacity_records (
    source_file        text    not null,
    source_line_number integer not null,
    record_id          text,
    period_start       text,
    team_id            text,
    designer_id        text,
    capacity_points    text,
    slides_completed   text,
    logic_version      text,
    updated_at         text,
    primary key (source_file, source_line_number)
);

