-- =============================================================================
-- 04_base_views.sql
-- Reusable building blocks. All analysis scripts (05-08) read from these views,
-- so the business definitions live in ONE place.
--
-- Business definitions used in the whole project
--   * Valid sale    : order_status NOT IN ('canceled', 'unavailable')
--   * Revenue       : SUM(order_items.price)                (product value only)
--   * GMV           : SUM(price + freight_value)            (what the customer pays)
--   * Complete months: 2017-01 .. 2018-08. Late 2016 and Sep-Oct 2018 contain
--                      only a handful of orders (see DQ1) and are excluded from trends.
--   * Late delivery : delivered_customer_date > estimated_delivery_date
--   * Customer      : customer_unique_id (NOT customer_id, which is per order)
-- =============================================================================


-- One row per order with item totals (items are the source of truth for revenue)
CREATE OR REPLACE VIEW v_order_totals AS
SELECT order_id,
       COUNT(*)                     AS n_items,
       COUNT(DISTINCT seller_id)    AS n_sellers,
       SUM(price)                   AS items_value,
       SUM(freight_value)           AS freight_value,
       SUM(price + freight_value)   AS gmv
FROM   order_items
GROUP  BY order_id;


-- Enriched orders: customer geography, totals and delivery metrics
CREATE OR REPLACE VIEW v_orders_enriched AS
SELECT o.order_id,
       o.customer_id,
       c.customer_unique_id,
       c.customer_state,
       c.customer_city,
       o.order_status,
       o.order_purchase_timestamp,
       DATE_TRUNC('month', o.order_purchase_timestamp)::date AS order_month,
       o.order_approved_at,
       o.order_delivered_carrier_date,
       o.order_delivered_customer_date,
       o.order_estimated_delivery_date,
       t.n_items,
       t.n_sellers,
       t.items_value,
       t.freight_value,
       t.gmv,
       -- delivery metrics (NULL when the order has not been delivered)
       EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
           AS delivery_days,
       EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_estimated_delivery_date)) / 86400.0
           AS delay_days,                       -- > 0 means late
       (o.order_delivered_customer_date > o.order_estimated_delivery_date)
           AS is_late,
       (o.order_status NOT IN ('canceled', 'unavailable'))
           AS is_valid_sale
FROM   orders o
JOIN   customers c        ON c.customer_id = o.customer_id
LEFT   JOIN v_order_totals t ON t.order_id = o.order_id;


-- Valid sales in complete months: the default population for trend analysis
CREATE OR REPLACE VIEW v_sales AS
SELECT *
FROM   v_orders_enriched
WHERE  is_valid_sale
  AND  n_items IS NOT NULL            -- a sale without items has no revenue (see DQ5)
  AND  order_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01';


-- One review score per order (a few orders have more than one review)
CREATE OR REPLACE VIEW v_order_review AS
SELECT order_id,
       AVG(review_score)::numeric(3,2) AS review_score,
       COUNT(*)                        AS n_reviews
FROM   order_reviews
GROUP  BY order_id;


-- Item level view with English category name and seller geography
CREATE OR REPLACE VIEW v_items_enriched AS
SELECT i.order_id,
       i.order_item_id,
       i.product_id,
       i.seller_id,
       i.price,
       i.freight_value,
       COALESCE(t.product_category_name_english, p.product_category_name, 'unknown') AS category,
       s.seller_state,
       s.seller_city
FROM   order_items i
JOIN   products p                       ON p.product_id = i.product_id
LEFT   JOIN product_category_translation t ON t.product_category_name = p.product_category_name
JOIN   sellers  s                       ON s.seller_id = i.seller_id;
