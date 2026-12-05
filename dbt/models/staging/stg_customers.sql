with source as (

    select * from {{ source('raw', 'customers') }}

),

cleaned as (

    select
        nullif(trim(customer_id), '')                  as customer_id,
        nullif(trim(customer_name), '')                as customer_name,
        upper(nullif(trim(country_code), ''))          as country_code,
        upper(nullif(trim(billing_currency), ''))      as billing_currency,

       util.try_date(signup_date) as signup_date,

        -- nilai tidak dikenal menjadi NULL, supaya terlihat oleh tes
        case lower(trim(is_test_account))
            when 'true'  then true
            when 't'     then true
            when '1'     then true
            when 'yes'   then true
            when 'y'     then true
            when 'false' then false
            when 'f'     then false
            when '0'     then false
            when 'no'    then false
            when 'n'     then false
        end                                            as is_test_account,

        lower(nullif(trim(account_status), ''))        as account_status,

        source_file,
        source_line_number
    from source

)

select * from cleaned