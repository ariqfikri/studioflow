select
    util.try_date(month_start)                           as month_start,
    util.try_numeric(application_net_revenue_usd)        as application_net_revenue_usd,
    util.try_numeric(manual_net_revenue_usd)             as manual_net_revenue_usd,
    util.try_numeric(expected_net_revenue_usd)           as expected_net_revenue_usd,
    util.try_int(expected_application_record_count)      as expected_application_record_count,
    util.try_int(expected_manual_record_count)           as expected_manual_record_count,
    source_file,
    source_line_number
from {{ source('raw', 'finance_control_totals') }}