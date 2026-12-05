{% macro ts_utc(col) -%}
to_char({{ col }} at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
{%- endmacro %}