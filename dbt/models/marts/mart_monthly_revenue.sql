with months as (

    select generate_series(
        '{{ var("reporting_start") }}'::timestamp,
        '{{ var("reporting_end") }}'::timestamp - interval '1 month',
        interval '1 month'
    )::date as month_start

),

events as (

    select
        date_trunc('month', occurred_at at time zone 'UTC')::date as month_start,
        source_system,
        signed_amount_usd
    from {{ ref('fct_revenue_events') }}

),

agg as (

    select
        month_start,
        sum(signed_amount_usd) filter (where source_system = 'application')       as application_raw,
        sum(signed_amount_usd) filter (where source_system = 'manual_adjustment') as manual_raw,
        count(*) filter (where source_system = 'application')                     as application_record_count,
        count(*) filter (where source_system = 'manual_adjustment')               as manual_record_count
    from events
    group by 1

),

combined as (

    select
        m.month_start,
        round(coalesce(a.application_raw, 0), 2)   as application_net_revenue_usd,
        round(coalesce(a.manual_raw, 0), 2)        as manual_net_revenue_usd,
        coalesce(a.application_record_count, 0)    as application_record_count,
        coalesce(a.manual_record_count, 0)         as manual_record_count,
        c.expected_net_revenue_usd                 as finance_control_total_usd,
        c.expected_application_record_count        as finance_expected_application_record_count,
        c.expected_manual_record_count             as finance_expected_manual_record_count
    from months as m
    left join agg as a on a.month_start = m.month_start
    left join {{ ref('stg_finance_controls') }} as c on c.month_start = m.month_start

)

select
    month_start,
    application_net_revenue_usd,
    manual_net_revenue_usd,
    application_net_revenue_usd + manual_net_revenue_usd                         as net_revenue_usd,
    finance_control_total_usd,
    application_net_revenue_usd + manual_net_revenue_usd - finance_control_total_usd as variance_usd,
    application_record_count,
    manual_record_count,
    finance_expected_application_record_count,
    finance_expected_manual_record_count,
    coalesce(
        abs(application_net_revenue_usd + manual_net_revenue_usd - finance_control_total_usd) <= 0.01
        and application_record_count = finance_expected_application_record_count
        and manual_record_count      = finance_expected_manual_record_count,
        false)                                                                    as is_reconciled
from combined
order by month_start