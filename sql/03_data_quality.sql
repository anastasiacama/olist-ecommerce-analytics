-- =============================================================================
-- 03_data_quality.sql
-- Data-quality audit BEFORE any analysis. Every check answers a concrete question
-- and the findings drive the cleaning rules used in the rest of the project.
-- =============================================================================


-- DQ1. Which period does the data cover, and which months are reliable?
SELECT DATE_TRUNC('month', order_purchase_timestamp)::date AS order_month,
       COUNT(*)                                            AS n_orders
FROM   orders
GROUP  BY 1
ORDER  BY 1;


-- DQ2. Order status distribution: which statuses count as a "real" sale?
SELECT order_status,
       COUNT(*)                                          AS n_orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM   orders
GROUP  BY order_status
ORDER  BY n_orders DESC;


-- DQ3. NULL audit on the order timestamps, split by status.
SELECT order_status,
       COUNT(*)                                                  AS n_orders,
       COUNT(*) FILTER (WHERE order_approved_at IS NULL)         AS missing_approved,
       COUNT(*) FILTER (WHERE order_delivered_carrier_date IS NULL)  AS missing_carrier,
       COUNT(*) FILTER (WHERE order_delivered_customer_date IS NULL) AS missing_delivered
FROM   orders
GROUP  BY order_status
ORDER  BY n_orders DESC;


-- DQ4. Logical inconsistencies in the order timeline
SELECT
    COUNT(*) FILTER (WHERE order_approved_at < order_purchase_timestamp)              AS approved_before_purchase,
    COUNT(*) FILTER (WHERE order_delivered_carrier_date < order_approved_at)          AS carrier_before_approval,
    COUNT(*) FILTER (WHERE order_delivered_customer_date < order_delivered_carrier_date) AS delivered_before_carrier,
    COUNT(*) FILTER (WHERE order_delivered_customer_date < order_purchase_timestamp)  AS delivered_before_purchase,
    COUNT(*) FILTER (WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL) AS delivered_without_date
FROM   orders;


-- DQ5. Orders without items, and orders without payments.
SELECT
    (SELECT COUNT(*) FROM orders o WHERE NOT EXISTS (SELECT 1 FROM order_items i WHERE i.order_id = o.order_id))    AS orders_without_items,
    (SELECT COUNT(*) FROM orders o WHERE NOT EXISTS (SELECT 1 FROM order_payments p WHERE p.order_id = o.order_id)) AS orders_without_payments,
    (SELECT COUNT(*) FROM orders o WHERE NOT EXISTS (SELECT 1 FROM order_reviews r WHERE r.order_id = o.order_id))  AS orders_without_reviews;


-- DQ6. customer_id vs customer_unique_id.
SELECT COUNT(DISTINCT customer_id)        AS distinct_customer_id,
       COUNT(DISTINCT customer_unique_id) AS distinct_customer_unique_id
FROM   customers;


-- DQ7. Do payments reconcile with items?  (items price + freight vs sum of payments)
WITH items AS (
    SELECT order_id, SUM(price + freight_value) AS items_total
    FROM   order_items
    GROUP  BY order_id
), pay AS (
    SELECT order_id, SUM(payment_value) AS paid_total
    FROM   order_payments
    GROUP  BY order_id
)
SELECT COUNT(*)                                                             AS n_orders_compared,
       COUNT(*) FILTER (WHERE ABS(i.items_total - p.paid_total) <= 0.05)    AS matching,
       COUNT(*) FILTER (WHERE ABS(i.items_total - p.paid_total) >  0.05)    AS mismatching,
       ROUND(100.0 * COUNT(*) FILTER (WHERE ABS(i.items_total - p.paid_total) > 0.05) / COUNT(*), 2) AS pct_mismatching
FROM   items i
JOIN   pay   p USING (order_id);


-- DQ8. Several reviews for the same order? 
SELECT reviews_per_order, COUNT(*) AS n_orders
FROM (
    SELECT order_id, COUNT(*) AS reviews_per_order
    FROM   order_reviews
    GROUP  BY order_id
) t
GROUP  BY reviews_per_order
ORDER  BY reviews_per_order;


-- DQ9. Products: missing category and categories without an English translation.
SELECT
    COUNT(*) FILTER (WHERE product_category_name IS NULL)                      AS products_without_category,
    COUNT(*) FILTER (WHERE product_category_name IS NOT NULL
                       AND product_category_name NOT IN (SELECT product_category_name FROM product_category_translation)) AS products_without_translation
FROM   products;

SELECT DISTINCT p.product_category_name AS category_without_translation
FROM   products p
LEFT   JOIN product_category_translation t USING (product_category_name)
WHERE  p.product_category_name IS NOT NULL
  AND  t.product_category_name IS NULL;


-- DQ10. Outliers: price and freight distribution (percentiles) to spot suspicious values.
SELECT MIN(price)                                              AS min_price,
       PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY price)     AS median_price,
       PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY price)     AS p99_price,
       MAX(price)                                              AS max_price,
       COUNT(*) FILTER (WHERE price <= 0)                      AS non_positive_prices,
       PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY freight_value) AS median_freight,
       PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY freight_value) AS p99_freight,
       COUNT(*) FILTER (WHERE freight_value = 0)               AS free_shipping_items
FROM   order_items;


-- DQ11. Payment types and installments sanity check.
SELECT payment_type,
       COUNT(*)                         AS n_payments,
       MIN(payment_installments)        AS min_installments,
       MAX(payment_installments)        AS max_installments,
       COUNT(*) FILTER (WHERE payment_value = 0) AS zero_value_payments
FROM   order_payments
GROUP  BY payment_type
ORDER  BY n_payments DESC;
