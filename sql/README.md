# SQL layer

All the SQL is written for **PostgreSQL 14+** (developed on 16) and is meant to be run in order.
Every script is commented with the business question it answers.

| Script | Purpose |
|---|---|
| `00_schema.sql` | Creates the raw tables (typed columns, primary keys). |
| `01_load_data.sql` | Loads the Kaggle CSVs with `\copy` and prints row counts. |
| `02_constraints_indexes.sql` | Adds foreign keys and indexes after loading. |
| `03_data_quality.sql` | 11 data-quality checks (nulls, inconsistent timestamps, orphan rows, reconciliation of payments vs items...). |
| `04_base_views.sql` | Business definitions in one place: valid sale, revenue, GMV, complete months, late delivery. |
| `05_sales_kpis.sql` | **Sales**: monthly trend with MoM/YoY, running total, Pareto by state, weekday/hour pattern, payment mix, basket size, freight burden. |
| `06_customers_retention.sql` | **Customers**: repeat rate, time to second order, cohort retention, RFM segmentation, value concentration. |
| `07_products_sellers.sql` | **Products & sellers**: top categories, Pareto, category growth, seller ranking and concentration, sellers to watch, supply vs demand by state. |
| `08_logistics_satisfaction.sql` | **Delivery & satisfaction**: delivery trend, worst states, lateness vs review score, delay buckets, stage-by-stage breakdown, same-state vs cross-state routes. |
| `09_export_marts.sql` | Builds `mart_orders`, `mart_order_items`, `mart_customers` and exports them to `data/processed/` for pandas (and, later, Excel and Power BI). |

## How to run

```bash
# 1. create the database (once)
createdb olist

# 2. from the PROJECT ROOT (so the relative CSV paths work)
psql -d olist -f sql/00_schema.sql
psql -d olist -f sql/01_load_data.sql
psql -d olist -f sql/02_constraints_indexes.sql
psql -d olist -f sql/04_base_views.sql
psql -d olist -f sql/06_customers_retention.sql   # also creates the v_rfm view used by 09
psql -d olist -f sql/09_export_marts.sql

# analysis scripts can be run (or copy-pasted query by query) in any order:
psql -d olist -f sql/03_data_quality.sql
psql -d olist -f sql/05_sales_kpis.sql
psql -d olist -f sql/07_products_sellers.sql
psql -d olist -f sql/08_logistics_satisfaction.sql
```

## Techniques demonstrated

CTEs (including chained CTEs) · window functions (`LAG`, `RANK`, `NTILE`, `ROW_NUMBER`, running totals,
share-of-total with `SUM() OVER ()`) · conditional aggregation (`FILTER`) · `PERCENTILE_CONT` ·
date arithmetic and `DATE_TRUNC` · cohort analysis · views as a semantic layer ·
`CREATE TABLE AS` marts · set-level data validation.
