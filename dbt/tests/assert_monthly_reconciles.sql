{{ config(tags=['gate']) }}

select
    month_start,
    net_revenue_usd,
    finance_control_total_usd,
    variance_usd
from {{ ref('mart_monthly_revenue') }}
where not is_reconciled