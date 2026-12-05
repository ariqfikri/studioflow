select metric_name
from {{ ref('mart_capacity_unified') }}
group by metric_name
having count(distinct metric_unit) > 1