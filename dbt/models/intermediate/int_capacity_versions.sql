with staged as (

    select
        s.*,
        md5(row(
            record_id,
            period_start,
            team_id,
            designer_id,
            trim_scale(capacity_points),
            trim_scale(slides_completed),
            logic_version
        )::text) as content_hash
    from {{ ref('stg_capacity_records') }} as s

),

ranked as (

    select
        *,
        row_number() over (
            partition by record_id
            order by updated_at desc nulls last, content_hash desc, source_line_number asc
        ) as version_rank,

        count(*) over (partition by record_id) as version_count,

        first_value(content_hash) over (
            partition by record_id
            order by updated_at desc nulls last, content_hash desc, source_line_number asc
        ) as winner_content_hash,

        first_value(source_line_number) over (
            partition by record_id
            order by updated_at desc nulls last, content_hash desc, source_line_number asc
        ) as winner_line_number,

        (   min(content_hash) over (partition by record_id, updated_at)
         <> max(content_hash) over (partition by record_id, updated_at)
        ) as has_same_timestamp_conflict

    from staged

)

select
    *,
    (version_rank = 1 and record_id is not null and updated_at is not null) as is_winner
from ranked