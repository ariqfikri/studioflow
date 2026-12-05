select
    nullif(trim(transaction_id), '')               as transaction_id,
    nullif(trim(customer_id), '')                  as customer_id,
    util.try_timestamptz(transaction_ts)           as transaction_ts,
    lower(nullif(trim(transaction_type), ''))      as transaction_type,
    lower(nullif(trim(status), ''))                as status,
    util.try_numeric(amount)                       as amount,
    upper(nullif(trim(currency), ''))              as currency,
    nullif(trim(provider_reference), '')           as provider_reference,
    util.try_timestamptz(ingested_at)              as ingested_at,
    source_file,
    source_line_number
from {{ source('raw', 'application_transactions') }}