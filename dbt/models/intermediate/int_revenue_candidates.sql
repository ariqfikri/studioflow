with app as (

    select
        'application'::text                                  as source_system,
        transaction_id                                       as source_record_id,
        source_file,
        source_line_number,
        customer_id,
        transaction_ts                                       as occurred_at,
        transaction_type                                     as event_type,
        case transaction_type
            when 'subscription_renewal' then 1
            when 'token_purchase'       then 1
            when 'refund'               then -1
            when 'chargeback'           then -1
        end                                                  as sign,
        coalesce(status = 'succeeded', false)                as is_status_eligible,
        amount,
        currency,
        ingested_at                                          as source_updated_at
    from {{ ref('int_app_txn_versions') }}
    where is_winner

),

manual as (

    select
        'manual_adjustment'::text                            as source_system,
        source_row_id                                        as source_record_id,
        source_file,
        source_line_number,
        customer_id,
        occurred_at,
        adjustment_type                                      as event_type,
        case adjustment_type
            when 'revenue_addition' then 1
            when 'refund'           then -1
        end                                                  as sign,
        coalesce(approval_status = 'approved', false)        as is_status_eligible,
        amount,
        currency,
        updated_at                                           as source_updated_at
    from {{ ref('int_manual_versions') }}
    where is_winner

),

unioned as (

    select * from app
    union all
    select * from manual

),

enriched as (

    select
        u.*,
        (c.customer_id is not null)                          as is_customer_known,
        coalesce(c.is_test_account, false)                   as is_test_account,
        (u.occurred_at at time zone 'UTC')                   as occurred_at_utc,
        fx.usd_per_unit
    from unioned as u
    left join {{ ref('stg_customers') }} as c
           on c.customer_id = u.customer_id
    left join {{ ref('stg_fx_rates') }} as fx
           on fx.month_start = date_trunc('month', u.occurred_at at time zone 'UTC')::date
          and fx.currency    = u.currency

),

flagged as (

    select
        *,
        (occurred_at is not null)                            as has_valid_timestamp,
        coalesce(
            occurred_at_utc >= '{{ var("reporting_start") }}'::timestamp
            and occurred_at_utc < '{{ var("reporting_end") }}'::timestamp,
            false)                                           as is_in_reporting_window,
        (amount is not null and amount >= 0)                 as has_valid_amount,
        (sign is not null)                                   as has_known_event_type,
        (occurred_at is not null and usd_per_unit is null)   as is_fx_rate_missing
    from enriched

)

select
    *,
    (    is_status_eligible
     and is_customer_known
     and not is_test_account
     and has_valid_timestamp
     and is_in_reporting_window
     and has_valid_amount
     and has_known_event_type
     and not is_fx_rate_missing) as is_accepted,

    case when     is_status_eligible
                  and is_customer_known
                  and not is_test_account
                  and has_valid_timestamp
                  and is_in_reporting_window
                  and has_valid_amount
                  and has_known_event_type
                  and not is_fx_rate_missing
         then sign * amount * usd_per_unit
    end as signed_amount_usd

from flagged