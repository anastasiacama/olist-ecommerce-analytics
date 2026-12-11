-- =============================================================================
-- 05_sales_kpis.sql
-- Business area 1: SALES PERFORMANCE
-- Population: v_sales (valid sales, complete months 2017-01 .. 2018-08)
-- =============================================================================


-- S1. How are revenue, orders and average order value evolving month by month?
WITH monthly AS (
    SELECT order_month,
           COUNT(*)                   AS n_orders,
           SUM(items_value)           AS revenue,
           SUM(gmv)                   AS gmv,
           AVG(items_value)           AS avg_order_value
    FROM   v_sales
    GROUP  BY order_month
)
SELECT order_month,
       n_orders,
       ROUND(revenue, 0)                                         AS revenue,
       ROUND(avg_order_value, 2)                                 AS avg_order_value,
       ROUND(100.0 * (revenue - LAG(revenue)     OVER w) / NULLIF(LAG(revenue)     OVER w, 0), 1) AS revenue_mom_pct,
       ROUND(100.0 * (revenue - LAG(revenue, 12) OVER w) / NULLIF(LAG(revenue, 12) OVER w, 0), 1) AS revenue_yoy_pct
FROM   monthly
WINDOW w AS (ORDER BY order_month)
ORDER  BY order_month;


-- S2. Cumulative revenue over time (running total) and share of the 20-month total.
WITH monthly AS (
    SELECT order_month, SUM(items_value) AS revenue
    FROM   v_sales
    GROUP  BY order_month
)
SELECT order_month,
       ROUND(revenue, 0)                                                   AS revenue,
       ROUND(SUM(revenue) OVER (ORDER BY order_month), 0)                  AS cumulative_revenue,
       ROUND(100.0 * SUM(revenue) OVER (ORDER BY order_month) / SUM(revenue) OVER (), 1) AS cumulative_pct
FROM   monthly
ORDER  BY order_month;


-- S3. Where does the money come from? Revenue by customer state with a Pareto view.
WITH by_state AS (
    SELECT customer_state,
           COUNT(*)         AS n_orders,
           SUM(items_value) AS revenue
    FROM   v_sales
    GROUP  BY customer_state
)
SELECT customer_state,
       n_orders,
       ROUND(revenue, 0)                                                         AS revenue,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 1)                          AS share_pct,
       ROUND(100.0 * SUM(revenue) OVER (ORDER BY revenue DESC) / SUM(revenue) OVER (), 1) AS cumulative_share_pct
FROM   by_state
ORDER  BY revenue DESC;


-- S4. When do customers buy? Order volume by weekday and hour (heat-map data).
SELECT EXTRACT(ISODOW FROM order_purchase_timestamp)::int AS iso_weekday,   -- 1 = Monday
       TO_CHAR(order_purchase_timestamp, 'Dy')            AS weekday,
       EXTRACT(HOUR FROM order_purchase_timestamp)::int   AS hour_of_day,
       COUNT(*)                                           AS n_orders
FROM   v_sales
GROUP  BY 1, 2, 3
ORDER  BY 1, 3;


-- S5. Which payment methods are used, and how much do customers rely on instalments?
SELECT p.payment_type,
       COUNT(DISTINCT p.order_id)                                          AS n_orders,
       ROUND(SUM(p.payment_value), 0)                                      AS total_value,
       ROUND(100.0 * SUM(p.payment_value) / SUM(SUM(p.payment_value)) OVER (), 1) AS value_share_pct,
       ROUND(AVG(p.payment_installments), 1)                               AS avg_installments,
       ROUND(AVG(p.payment_value), 2)                                      AS avg_payment_value
FROM   order_payments p
JOIN   v_sales s ON s.order_id = p.order_id
GROUP  BY p.payment_type
ORDER  BY total_value DESC;


-- S6. Basket size: how many items per order, and how does it affect order value?
SELECT CASE WHEN n_items = 1 THEN '1 item'
            WHEN n_items = 2 THEN '2 items'
            ELSE '3+ items' END                       AS basket_size,
       COUNT(*)                                       AS n_orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_orders,
       ROUND(AVG(items_value), 2)                     AS avg_items_value,
       ROUND(AVG(freight_value), 2)                   AS avg_freight
FROM   v_sales
GROUP  BY 1
ORDER  BY 1;


-- S7. Is shipping a barrier? Freight as a percentage of product price, by order-value band.
SELECT CASE WHEN items_value < 50  THEN 'a) < 50'
            WHEN items_value < 100 THEN 'b) 50-100'
            WHEN items_value < 200 THEN 'c) 100-200'
            ELSE 'd) 200+' END                        AS order_value_band,
       COUNT(*)                                       AS n_orders,
       ROUND(100.0 * SUM(freight_value) / SUM(items_value), 1) AS freight_pct_of_value
FROM   v_sales
GROUP  BY 1
ORDER  BY 1;
