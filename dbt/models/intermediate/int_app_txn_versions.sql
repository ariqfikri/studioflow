with staged as (

    select
        s.*,
        md5(row(
            transaction_id,
            customer_id,
            transaction_ts at time zone 'UTC',
            transaction_type,
            status,
            trim_scale(amount),
            currency,
            provider_reference
        )::text) as content_hash
    from {{ ref('stg_application_transactions') }} as s

),

ranked as (

    select
        *,
        row_number() over (
            partition by transaction_id
            order by ingested_at desc nulls last, content_hash desc, source_line_number asc
        ) as version_rank,

        count(*) over (partition by transaction_id) as version_count,

        first_value(content_hash) over (
            partition by transaction_id
            order by ingested_at desc nulls last, content_hash desc, source_line_number asc
        ) as winner_content_hash,

        (   min(content_hash) over (partition by transaction_id, ingested_at)
         <> max(content_hash) over (partition by transaction_id, ingested_at)
        ) as has_same_timestamp_conflict

    from staged

)

select
    *,
    (version_rank = 1
        and transaction_id is not null
        and ingested_at is not null) as is_winner
from ranked