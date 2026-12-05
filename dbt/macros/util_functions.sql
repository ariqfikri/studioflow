{% macro create_util_functions() %}

create schema if not exists util;

create or replace function util.try_numeric(v text) returns numeric
language plpgsql stable as $fn$
begin
    if v is null or btrim(v) !~ '^[+-]?[0-9]+(\.[0-9]+)?$' then
        return null;
    end if;
    return btrim(v)::numeric;
exception when others then
    return null;
end
$fn$;

create or replace function util.try_int(v text) returns integer
language plpgsql stable as $fn$
begin
    if v is null or btrim(v) !~ '^[+-]?[0-9]+$' then
        return null;
    end if;
    return btrim(v)::integer;
exception when others then
    return null;
end
$fn$;

create or replace function util.try_date(v text) returns date
language plpgsql stable as $fn$
begin
    if v is null or btrim(v) !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then
        return null;
    end if;
    return btrim(v)::date;
exception when others then
    return null;
end
$fn$;

create or replace function util.try_timestamptz(v text) returns timestamptz
language plpgsql stable as $fn$
declare
    s text := btrim(v);
begin
    if s is null then
        return null;
    end if;
    if s ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then
        return (s::date)::timestamp at time zone 'UTC';
    end if;
    if s !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}[ T][0-9]{2}:[0-9]{2}(:[0-9]{2}(\.[0-9]+)?)?(Z|[+-][0-9]{2}(:?[0-9]{2})?)?$' then
        return null;
    end if;
    if s ~ '[0-9](Z|[+-][0-9]{2}(:?[0-9]{2})?)$' then
        return s::timestamptz;
    end if;
    return s::timestamp at time zone 'UTC';
exception when others then
    return null;
end
$fn$;

{% endmacro %}