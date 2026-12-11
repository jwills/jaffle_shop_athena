# Jaffle Shop on Amazon Athena (DuckDB Engine)

A standalone `jaffle_shop` demo project running [`dbt-duckdb`](https://github.com/duckdb/dbt-duckdb) against an Amazon Athena DuckDB-backed workgroup via DuckDB 2.0.1+'s official `athena` extension (`aws.amazon.com`).

## Prerequisites

- Python >= 3.11
- AWS credentials resolvable via the standard credential chain (`AWS_PROFILE`, `~/.aws/credentials`, SSO, IAM role, etc.)
- An AWS environment with:
  1. An **Amazon Athena workgroup** configured with the **DuckDB** engine
  2. An **AWS Glue database** (schema) for the project's tables and views (will be created if it doesn't exist and your IAM role allows `glue:CreateDatabase`)
  3. An **S3 bucket/prefix** writable by your IAM credentials and Athena workgroup for Hive/Iceberg table storage

## Setup

### 1. Install dependencies

Using [`uv`](https://docs.astral.sh/uv/):

```bash
uv sync
```

Or with `pip`:

```bash
python -m venv .venv
source .venv/bin/activate
pip install .
```

> **Note:** `pyproject.toml` currently installs `dbt-duckdb` from `main` until the Athena catalog support lands in a PyPI release.

### 2. Configure environment variables

Copy `.env.example` to `.env` and fill in your AWS / Athena values:

```bash
cp .env.example .env
# edit .env with your workgroup, S3 prefix, schema, and region
set -a && source .env && set +a
```

| Variable | Required | Default | Purpose |
| --- | --- | --- | --- |
| `ATHENA_WORKGROUP` | Yes | — | Athena DuckDB-backed workgroup name |
| `ATHENA_S3_PREFIX` | Yes | — | Base S3 prefix used by `macros/create_table_options.sql` |
| `ATHENA_SCHEMA` | No | `jaffle_shop` | Target Glue database |
| `AWS_REGION` | No | `us-east-1` | AWS region for Athena, Glue, and S3 |
| `AWS_PROFILE` | No | — | Optional AWS CLI profile name |

## Running the project

```bash
# Verify connection to Athena
uv run dbt debug --profiles-dir .

# Load raw jaffle-shop CSVs as Hive tables (use --full-refresh on re-runs since Athena rejects TRUNCATE)
uv run dbt seed --full-refresh --profiles-dir .

# Build staging views + Iceberg customers table + partitioned Iceberg incremental orders table
uv run dbt run --profiles-dir .

# Run all 16 data tests
uv run dbt test --profiles-dir .

# Re-run to exercise in-place view/table rebuilds and remote dbt_temp incremental delete+insert
uv run dbt run --profiles-dir .
```

## Architecture & Athena-specific notes

- **Autocommit (`disable_transactions: true`)**: Athena does not support explicit multi-statement transactions, so `profiles.yml` sets `disable_transactions: true`.
- **Hive seeds + Iceberg marts**: Raw seeds (`raw_*`) are materialized as `HIVE` tables because Athena Glue views (`stg_*`) read Hive tables, while mart models (`customers`, `orders`) use `ICEBERG` for full DML (`DELETE`/`INSERT`) incremental support and native `PARTITIONED BY`.
- **`macros/create_table_options.sql`**: Emits `WITH (type = '...', location = '...')` for every table (including `dbt_temp` staging tables), appending `invocation_id` to Hive table locations so `DROP` + `CREATE` rebuilds never read stale Parquet files.
- **Retries**: `profiles.yml` includes `CatalogException` in `retries.retryable_exceptions` because Athena's DuckDB extension occasionally requires a single retry right after `CREATE TABLE` before the newly created table is visible to the planner.
