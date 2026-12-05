with source_rows as (

    select source_file, source_line_number from {{ source('raw', 'capacity_records') }}
    union all
    select source_file, source_line_number from {{ source('raw', 'rejected_rows') }}
    where source_file = 'capacity_records.csv'

),

accepted as (
    select source_file, source_line_number from {{ ref('mart_capacity_unified') }}
),

issues as (
    select source_file, source_line_number from {{ ref('dq_capacity_issues') }}
    union
    select source_file, source_line_number from {{ ref('dq_revenue_issues') }}
)

select s.source_file, s.source_line_number
from source_rows as s
left join accepted as a using (source_file, source_line_number)
left join issues   as i using (source_file, source_line_number)
where a.source_line_number is null
  and i.source_line_number is null