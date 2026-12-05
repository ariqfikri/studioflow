select
    util.try_date(month_start)               as month_start,
    upper(nullif(trim(currency), ''))        as currency,
    util.try_numeric(usd_per_unit)           as usd_per_unit,
    source_file,
    source_line_number
from {{ source('raw', 'fx_rates') }}