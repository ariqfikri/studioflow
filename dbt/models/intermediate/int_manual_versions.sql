with staged as (

    select
        s.*,
        md5(row(
            source_row_id,
            occurred_at at time zone 'UTC',
            customer_id,
            adjustment_type,
            trim_scale(amount),
            currency,
            reason,
            approval_status,
            updated_at at time zone 'UTC'
        )::text) as content_hash
    from {{ ref('stg_manual_adjustments') }} as s

),

with_latest as (

    select
        *,
        max(updated_at) over (partition by source_row_id) as latest_updated_at
    from staged

),

ranked as (

    select
        *,
        row_number() over (
            partition by source_row_id
            order by updated_at desc nulls last, content_hash desc, source_line_number asc
        ) as version_rank,

        count(*) over (partition by source_row_id) as version_count,

        (   min(content_hash) filter (where updated_at = latest_updated_at)
                over (partition by source_row_id)
         <> max(content_hash) filter (where updated_at = latest_updated_at)
                over (partition by source_row_id)
        ) as ambiguous_raw

    from with_latest

),

flagged as (

    select
        *,
        (source_row_id is not null and coalesce(ambiguous_raw, false)) as is_ambiguous
    from ranked

)

select
    *,
    (is_ambiguous and updated_at = latest_updated_at)             as is_ambiguous_version,
    (source_row_id is not null
        and updated_at is not null
        and version_rank = 1
        and not is_ambiguous)                                     as is_winner
from flagged