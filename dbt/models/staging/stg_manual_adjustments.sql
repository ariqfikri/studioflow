select
    nullif(trim(source_row_id), '')                as source_row_id,
    util.try_int(spreadsheet_row)                  as spreadsheet_row,
    util.try_timestamptz(occurred_at)              as occurred_at,
    nullif(trim(customer_id), '')                  as customer_id,
    lower(nullif(trim(adjustment_type), ''))       as adjustment_type,
    util.try_numeric(amount)                       as amount,
    upper(nullif(trim(currency), ''))              as currency,
    nullif(trim(reason), '')                       as reason,
    lower(nullif(trim(approval_status), ''))       as approval_status,
    util.try_timestamptz(updated_at)               as updated_at,
    source_file,
    source_line_number
from {{ source('raw', 'manual_adjustments') }}