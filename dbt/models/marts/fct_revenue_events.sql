select
    md5(concat_ws('|', source_system, source_record_id))  as revenue_event_key,
    source_system,
    source_record_id,
    customer_id,
    occurred_at,
    event_type,
    signed_amount_usd,
    source_updated_at,
    currency                                              as source_currency,
    amount                                                as source_amount,
    usd_per_unit                                          as fx_usd_per_unit,
    source_file,
    source_line_number
from {{ ref('int_revenue_candidates') }}
where is_accepted