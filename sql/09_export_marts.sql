-- =============================================================================
-- 09_export_marts.sql
-- Builds three analysis-ready tables ("marts") and exports them to data/processed/.
-- These CSVs are the hand-off between SQL and the rest of the project:
--     mart_orders      -> pandas EDA, Excel report, Power BI (fact table)
--     mart_order_items -> Power BI (category / seller analysis)
--     mart_customers   -> RFM clustering in Python, Power BI customer page
--
-- Run from the PROJECT ROOT (same as 01_load_data.sql):
--     psql -d olist -f sql/09_export_marts.sql
-- Requires 04_base_views.sql and 06_customers_retention.sql (v_rfm) to have been run.
-- =============================================================================


-- ---------------------------------------------------------------------------
-- mart_orders: one row per order (ALL statuses; filter on is_valid_sale downstream)
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS mart_orders;
CREATE TABLE mart_orders AS
WITH pay AS (
    SELECT order_id,
           SUM(payment_value)        AS payment_total,
           MAX(payment_installments) AS max_installments,
           COUNT(*)                  AS n_payments
    FROM   order_payments
    GROUP  BY order_id
), main_pay AS (
    SELECT order_id, payment_type AS main_payment_type
    FROM (
        SELECT order_id, payment_type,
               ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY payment_value DESC, payment_sequential) AS rn
        FROM   order_payments
    ) t
    WHERE rn = 1
)
SELECT e.order_id,
       e.customer_unique_id,
       e.customer_state,
       e.customer_city,
       e.order_status,
       e.is_valid_sale,
       e.order_purchase_timestamp,
       e.order_month,
       e.order_approved_at,
       e.order_delivered_carrier_date,
       e.order_delivered_customer_date,
       e.order_estimated_delivery_date,
       e.n_items,
       e.n_sellers,
       e.items_value,
       e.freight_value,
       e.gmv,
       ROUND(e.delivery_days::numeric, 2) AS delivery_days,
       ROUND(e.delay_days::numeric, 2)    AS delay_days,
       e.is_late,
       r.review_score,
       p.payment_total,
       p.max_installments,
       p.n_payments,
       mp.main_payment_type
FROM   v_orders_enriched e
LEFT   JOIN v_order_review r ON r.order_id = e.order_id
LEFT   JOIN pay            p ON p.order_id = e.order_id
LEFT   JOIN main_pay      mp ON mp.order_id = e.order_id;


-- ---------------------------------------------------------------------------
-- mart_order_items: one row per item, with category, seller and product attributes
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS mart_order_items;
CREATE TABLE mart_order_items AS
SELECT i.order_id,
       i.order_item_id,
       i.product_id,
       i.seller_id,
       i.category,
       i.seller_state,
       i.seller_city,
       i.price,
       i.freight_value,
       o.order_month,
       o.customer_state,
       o.is_valid_sale,
       p.product_weight_g,
       p.product_photos_qty
FROM   v_items_enriched i
JOIN   v_orders_enriched o ON o.order_id = i.order_id
JOIN   products p          ON p.product_id = i.product_id;


-- ---------------------------------------------------------------------------
-- mart_customers: one row per customer (RFM + segment + first purchase month)
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS mart_customers;
CREATE TABLE mart_customers AS
SELECT r.*,
       f.first_order_month,
       (r.frequency > 1) AS is_repeat_customer
FROM   v_rfm r
JOIN  (
    SELECT customer_unique_id, MIN(order_month) AS first_order_month
    FROM   v_orders_enriched
    WHERE  is_valid_sale AND n_items IS NOT NULL
    GROUP  BY customer_unique_id
) f USING (customer_unique_id);


-- ---------------------------------------------------------------------------
-- Export to CSV (psql \copy: the files are written on YOUR machine)
-- ---------------------------------------------------------------------------
\copy (SELECT * FROM mart_orders)      TO 'data/processed/mart_orders.csv'      WITH (FORMAT csv, HEADER true)
\copy (SELECT * FROM mart_order_items) TO 'data/processed/mart_order_items.csv' WITH (FORMAT csv, HEADER true)
\copy (SELECT * FROM mart_customers)   TO 'data/processed/mart_customers.csv'   WITH (FORMAT csv, HEADER true)
