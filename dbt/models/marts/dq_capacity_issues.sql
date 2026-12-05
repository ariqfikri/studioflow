with run_info as (

    select '{{ run_started_at }}'::timestamptz as detected_at

),

version_issues as (

    select
        v.source_file,
        v.source_line_number,
        'capacity'::text as source_system,
        v.record_id      as source_record_id,
        case when v.content_hash = v.winner_content_hash
             then 'duplicate_delivery' else 'superseded_version' end as reason_code,
        jsonb_build_object(
            'version_rank',              v.version_rank,
            'updated_at',                {{ ts_utc('v.updated_at') }},
            'winner_source_line_number', v.winner_line_number,
            'same_timestamp_conflict',   v.has_same_timestamp_conflict,
            'logic_version',             v.logic_version
        ) as context
    from {{ ref('int_capacity_versions') }} as v
    where not v.is_winner
      and v.record_id is not null
      and v.updated_at is not null

),

key_issues as (

    select
        v.source_file,
        v.source_line_number,
        'capacity'::text                                      as source_system,
        v.source_file || ':' || v.source_line_number          as source_record_id,
        'missing_stable_key'::text                            as reason_code,
        jsonb_build_object('raw_value', r.record_id)          as context
    from {{ ref('int_capacity_versions') }} as v
    join {{ source('raw', 'capacity_records') }} as r
         using (source_file, source_line_number)
    where v.record_id is null

),

version_ts_issues as (

    select
        v.source_file,
        v.source_line_number,
        'capacity'::text                                      as source_system,
        coalesce(v.record_id, v.source_file || ':' || v.source_line_number) as source_record_id,
        'invalid_timestamp'::text                             as reason_code,
        jsonb_build_object('field', 'updated_at', 'raw_value', r.updated_at) as context
    from {{ ref('int_capacity_versions') }} as v
    join {{ source('raw', 'capacity_records') }} as r
         using (source_file, source_line_number)
    where v.updated_at is null

),

resolved_issues as (

    select
        c.source_file,
        c.source_line_number,
        'capacity'::text as source_system,
        c.record_id      as source_record_id,
        x.reason_code,
        x.context
    from {{ ref('int_capacity_resolved') }} as c
    join {{ source('raw', 'capacity_records') }} as r
         using (source_file, source_line_number)
    cross join lateral (values
        ('unknown_logic_version',
            not c.is_logic_version_known,
            jsonb_build_object('logic_version', c.logic_version)),
        ('invalid_timestamp',
            c.period_start is null,
            jsonb_build_object('field', 'period_start', 'raw_value', r.period_start)),
        ('missing_owner',
            c.is_logic_version_known and c.owner_id is null,
            jsonb_build_object('owner_type', c.owner_type,
                               'team_id', c.team_id, 'designer_id', c.designer_id)),
        ('missing_measure',
            c.is_logic_version_known and c.metric_value is null,
            jsonb_build_object('source_column', c.source_column,
                               'raw_capacity_points', r.capacity_points,
                               'raw_slides_completed', r.slides_completed))
    ) as x(reason_code, is_hit, context)
    where x.is_hit

),

unioned as (

    select * from version_issues
    union all select * from key_issues
    union all select * from version_ts_issues
    union all select * from resolved_issues

)

select
    u.source_file,
    u.source_line_number,
    u.source_system,
    u.source_record_id,
    u.reason_code,
    rc.severity,
    ri.detected_at,
    u.context
from unioned as u
left join {{ ref('dq_reason_codes') }} as rc on rc.reason_code = u.reason_code
cross join run_info as ri