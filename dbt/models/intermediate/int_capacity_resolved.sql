with winners as (

    select * from {{ ref('int_capacity_versions') }}
    where is_winner

),

mapped as (

    select
        w.*,
        m.owner_type,
        m.metric_name,
        m.metric_unit,
        m.source_column,
        (m.logic_version is not null)                              as is_logic_version_known,
        to_jsonb(w) ->> (m.owner_type || '_id')                    as owner_id,
        util.try_numeric(to_jsonb(w) ->> m.source_column)          as metric_value
    from winners as w
    left join {{ ref('capacity_logic_versions') }} as m
           on m.logic_version = w.logic_version

)

select
    *,
    (    is_logic_version_known
     and period_start is not null
     and owner_id     is not null
     and metric_value is not null) as is_accepted
from mapped