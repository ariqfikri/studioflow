with run_info as (

    select '{{ run_started_at }}'::timestamptz as detected_at

),

-- 1. baris yang ditolak loader (struktur rusak)
rejected as (

    select
        r.source_file,
        r.source_line_number,
        case r.source_file
            when 'application_transactions.csv' then 'application'
            when 'manual_adjustments.csv'       then 'manual_adjustment'
            else regexp_replace(r.source_file, '\.csv$', '')
        end as source_system,
        case
            when r.source_file in ('application_transactions.csv', 'manual_adjustments.csv')
                then coalesce(nullif(trim(split_part(r.raw_line, ',', 1)), ''),
                              r.source_file || ':' || r.source_line_number)
            else r.source_file || ':' || r.source_line_number
        end as source_record_id,
        r.reason_code,
        jsonb_build_object(
            'expected_fields', r.expected_fields,
            'actual_fields',   r.actual_fields,
            'raw_line',        r.raw_line
        ) as context
    from {{ source('raw', 'rejected_rows') }} as r

),

-- 2. aplikasi: masalah versi
app_all as (

    select
        v.*,
        first_value(v.source_line_number) over (
            partition by v.transaction_id order by v.version_rank
        ) as winner_line_number
    from {{ ref('int_app_txn_versions') }} as v

),

app_version_issues as (

    select
        a.source_file,
        a.source_line_number,
        'application'::text as source_system,
        a.transaction_id    as source_record_id,
        case when a.content_hash = a.winner_content_hash
             then 'duplicate_delivery' else 'superseded_version' end as reason_code,
        jsonb_build_object(
            'version_rank',              a.version_rank,
            'ingested_at',               {{ ts_utc('a.ingested_at') }},
            'winner_source_line_number', a.winner_line_number,
            'same_timestamp_conflict',   a.has_same_timestamp_conflict,
            'status',                    a.status,
            'amount',                    a.amount
        ) as context
    from app_all as a
    where not a.is_winner
      and a.transaction_id is not null
      and a.ingested_at is not null

),

app_key_issues as (

    select
        a.source_file,
        a.source_line_number,
        'application'::text                                  as source_system,
        a.source_file || ':' || a.source_line_number         as source_record_id,
        'missing_stable_key'::text                           as reason_code,
        jsonb_build_object('raw_value', r.transaction_id)    as context
    from {{ ref('int_app_txn_versions') }} as a
    join {{ source('raw', 'application_transactions') }} as r
         using (source_file, source_line_number)
    where a.transaction_id is null

),

app_version_ts_issues as (

    select
        a.source_file,
        a.source_line_number,
        'application'::text                                  as source_system,
        coalesce(a.transaction_id, a.source_file || ':' || a.source_line_number) as source_record_id,
        'invalid_timestamp'::text                            as reason_code,
        jsonb_build_object('field', 'ingested_at', 'raw_value', r.ingested_at) as context
    from {{ ref('int_app_txn_versions') }} as a
    join {{ source('raw', 'application_transactions') }} as r
         using (source_file, source_line_number)
    where a.ingested_at is null

),

-- 3. manual: masalah versi
ambiguous_groups as (

    select
        source_row_id,
        jsonb_agg(source_line_number order by source_line_number) as conflicting_lines
    from {{ ref('int_manual_versions') }}
    where is_ambiguous_version
    group by 1

),

manual_all as (

    select
        v.*,
        first_value(v.content_hash) over (
            partition by v.source_row_id order by v.version_rank
        ) as winner_content_hash,
        first_value(v.source_line_number) over (
            partition by v.source_row_id order by v.version_rank
        ) as winner_line_number
    from {{ ref('int_manual_versions') }} as v

),

manual_version_issues as (

    select
        m.source_file,
        m.source_line_number,
        'manual_adjustment'::text as source_system,
        m.source_row_id           as source_record_id,
        case when m.is_ambiguous_version              then 'ambiguous_source_version'
             when m.content_hash = m.winner_content_hash then 'duplicate_delivery'
             else 'superseded_version' end as reason_code,
        case when m.is_ambiguous_version then
            jsonb_build_object(
                'decision_required_from',   'Finance'::text,
                'decision_reference',       'FIN-DECISION-' || m.source_row_id,
                'question',                 'Versi mana yang sah untuk kunci ini? Semua versi teratas dikarantina dan dikecualikan dari revenue sampai ada keputusan.'::text,
                'conflicting_source_lines', g.conflicting_lines,
                'updated_at',               {{ ts_utc('m.updated_at') }},
                'adjustment_type',          m.adjustment_type,
                'amount',                   m.amount,
                'currency',                 m.currency,
                'approval_status',          m.approval_status,
                'reason',                   m.reason
            )
        else
            jsonb_build_object(
                'version_rank',              m.version_rank,
                'updated_at',                {{ ts_utc('m.updated_at') }},
                'winner_source_line_number', m.winner_line_number,
                'approval_status',           m.approval_status,
                'amount',                    m.amount
            )
        end as context
    from manual_all as m
    left join ambiguous_groups as g on g.source_row_id = m.source_row_id
    where not m.is_winner
      and m.source_row_id is not null
      and m.updated_at is not null

),

manual_key_issues as (

    select
        m.source_file,
        m.source_line_number,
        'manual_adjustment'::text                            as source_system,
        m.source_file || ':' || m.source_line_number         as source_record_id,
        'missing_stable_key'::text                           as reason_code,
        jsonb_build_object('raw_value', r.source_row_id)     as context
    from {{ ref('int_manual_versions') }} as m
    join {{ source('raw', 'manual_adjustments') }} as r
         using (source_file, source_line_number)
    where m.source_row_id is null

),

manual_version_ts_issues as (

    select
        m.source_file,
        m.source_line_number,
        'manual_adjustment'::text                            as source_system,
        coalesce(m.source_row_id, m.source_file || ':' || m.source_line_number) as source_record_id,
        'invalid_timestamp'::text                            as reason_code,
        jsonb_build_object('field', 'updated_at', 'raw_value', r.updated_at) as context
    from {{ ref('int_manual_versions') }} as m
    join {{ source('raw', 'manual_adjustments') }} as r
         using (source_file, source_line_number)
    where m.updated_at is null

),

-- 4. kelayakan versi pemenang (aplikasi dan manual)
candidate_ctx as (

    select
        c.*,
        s.status        as observed_status,
        r.transaction_ts as raw_occurred_at,
        r.amount        as raw_amount
    from {{ ref('int_revenue_candidates') }} as c
    join {{ ref('stg_application_transactions') }} as s
         using (source_file, source_line_number)
    join {{ source('raw', 'application_transactions') }} as r
         using (source_file, source_line_number)
    where c.source_system = 'application'

    union all

    select
        c.*,
        s.approval_status,
        r.occurred_at,
        r.amount
    from {{ ref('int_revenue_candidates') }} as c
    join {{ ref('stg_manual_adjustments') }} as s
         using (source_file, source_line_number)
    join {{ source('raw', 'manual_adjustments') }} as r
         using (source_file, source_line_number)
    where c.source_system = 'manual_adjustment'

),

eligibility_issues as (

    select
        c.source_file,
        c.source_line_number,
        c.source_system,
        c.source_record_id,
        x.reason_code,
        x.context
    from candidate_ctx as c
    cross join lateral (values
        ('failed_transaction',
            c.source_system = 'application' and not c.is_status_eligible,
            jsonb_build_object('status', c.observed_status)),
        ('unapproved_adjustment',
            c.source_system = 'manual_adjustment' and not c.is_status_eligible,
            jsonb_build_object('approval_status', c.observed_status)),
        ('invalid_timestamp',
            not c.has_valid_timestamp,
            jsonb_build_object('field', 'occurred_at', 'raw_value', c.raw_occurred_at)),
        ('orphan_customer',
            not c.is_customer_known,
            jsonb_build_object('customer_id', c.customer_id)),
        ('test_account',
            c.is_test_account,
            jsonb_build_object('customer_id', c.customer_id)),
        ('invalid_amount',
            not c.has_valid_amount,
            jsonb_build_object('raw_value', c.raw_amount)),
        ('unknown_event_type',
            not c.has_known_event_type,
            jsonb_build_object('event_type', c.event_type)),
        ('outside_reporting_window',
            c.has_valid_timestamp and not c.is_in_reporting_window,
            jsonb_build_object(
                'occurred_at',  {{ ts_utc('c.occurred_at') }},
                'window_start', '{{ var("reporting_start") }}'::text,
                'window_end',   '{{ var("reporting_end") }}'::text)),
        ('unsupported_currency',
            c.is_fx_rate_missing and c.is_in_reporting_window,
            jsonb_build_object(
                'currency', c.currency,
                'month',    to_char(c.occurred_at_utc, 'YYYY-MM-01')))
    ) as x(reason_code, is_hit, context)
    where x.is_hit

),

unioned as (

    select source_file, source_line_number, source_system, source_record_id, reason_code, context from rejected
    union all
    select source_file, source_line_number, source_system, source_record_id, reason_code, context from app_version_issues
    union all
    select source_file, source_line_number, source_system, source_record_id, reason_code, context from app_key_issues
    union all
    select source_file, source_line_number, source_system, source_record_id, reason_code, context from app_version_ts_issues
    union all
    select source_file, source_line_number, source_system, source_record_id, reason_code, context from manual_version_issues
    union all
    select source_file, source_line_number, source_system, source_record_id, reason_code, context from manual_key_issues
    union all
    select source_file, source_line_number, source_system, source_record_id, reason_code, context from manual_version_ts_issues
    union all
    select source_file, source_line_number, source_system, source_record_id, reason_code, context from eligibility_issues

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