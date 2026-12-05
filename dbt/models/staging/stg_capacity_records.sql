select
    nullif(trim(record_id), '')              as record_id,
    util.try_date(period_start)              as period_start,
    nullif(trim(team_id), '')                as team_id,
    nullif(trim(designer_id), '')            as designer_id,
    util.try_numeric(capacity_points)        as capacity_points,
    util.try_numeric(slides_completed)       as slides_completed,
    lower(nullif(trim(logic_version), ''))   as logic_version,
    util.try_timestamptz(updated_at)         as updated_at,
    source_file,
    source_line_number
from {{ source('raw', 'capacity_records') }}