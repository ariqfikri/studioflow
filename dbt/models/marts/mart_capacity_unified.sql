select
    period_start,
    owner_type,
    owner_id,
    team_id,
    metric_name,
    metric_unit,
    metric_value,
    logic_version,
    record_id          as source_record_id,
    updated_at         as source_updated_at,
    source_file,
    source_line_number
from {{ ref('int_capacity_resolved') }}
where is_accepted