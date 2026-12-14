{% macro duckdb__create_table_options(relation, temporary) -%}
  {%- set s3_prefix = var('athena_s3_prefix', '') | trim -%}
  {%- if s3_prefix -%}
    {%- set base = s3_prefix.rstrip('/') -%}
    {%- set table_type = config.get('athena_table_type', 'ICEBERG') -%}
    {#-- Hive tables scan every file under their S3 prefix, so include invocation_id
         to avoid reading stale files after a DROP + CREATE rebuild. Iceberg tracks
         active files via metadata, so a stable prefix per relation works cleanly. --#}
    {%- if table_type | upper == 'HIVE' -%}
      {%- set loc = base ~ '/jaffle_shop/' ~ relation.schema ~ '/' ~ relation.identifier ~ '/' ~ invocation_id -%}
    {%- else -%}
      {%- set loc = base ~ '/jaffle_shop/' ~ relation.schema ~ '/' ~ relation.identifier -%}
    {%- endif -%}
    {{ return("with (type = '" ~ table_type ~ "', location = '" ~ loc ~ "')") }}
  {%- endif -%}

  {{ return('') }}
{%- endmacro %}
