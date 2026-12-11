-- =============================================================================
-- 06_customers_retention.sql
-- Business area 2: CUSTOMERS, RETENTION AND SEGMENTATION
-- Customers are identified by customer_unique_id (see DQ6).
-- =============================================================================


-- C1. How many customers come back?  (repeat rate and revenue weight of repeaters)
WITH per_customer AS (
    SELECT customer_unique_id,
           COUNT(*)         AS n_orders,
           SUM(items_value) AS revenue
    FROM   v_sales
    GROUP  BY customer_unique_id
)
SELECT COUNT(*)                                                           AS n_customers,
       COUNT(*) FILTER (WHERE n_orders > 1)                               AS repeat_customers,
       ROUND(100.0 * COUNT(*) FILTER (WHERE n_orders > 1) / COUNT(*), 2)  AS repeat_rate_pct,
       ROUND(100.0 * SUM(revenue) FILTER (WHERE n_orders > 1) / SUM(revenue), 2) AS revenue_share_of_repeaters_pct
FROM   per_customer;


-- C2. How long does it take a repeat customer to place the second order?
WITH ranked AS (
    SELECT customer_unique_id,
           order_purchase_timestamp AS ts,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY order_purchase_timestamp) AS rn
    FROM   v_orders_enriched
    WHERE  is_valid_sale AND n_items IS NOT NULL
), gaps AS (
    SELECT a.customer_unique_id,
           EXTRACT(EPOCH FROM (b.ts - a.ts)) / 86400.0 AS days_to_second_order
    FROM   ranked a
    JOIN   ranked b ON b.customer_unique_id = a.customer_unique_id AND a.rn = 1 AND b.rn = 2
)
SELECT COUNT(*)                                                                 AS n_repeat_customers,
       ROUND(AVG(days_to_second_order)::numeric, 1)                             AS avg_days,
       ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY days_to_second_order)::numeric, 1) AS p25_days,
       ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY days_to_second_order)::numeric, 1) AS median_days,
       ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY days_to_second_order)::numeric, 1) AS p75_days,
       COUNT(*) FILTER (WHERE days_to_second_order < 1)                         AS same_day_repeats   -- possible split orders
FROM   gaps;


-- C3. Cohort retention: for customers whose FIRST purchase was in month X,
--     what percentage buys again 1, 2, ... 6 months later?
WITH customer_months AS (
    SELECT DISTINCT customer_unique_id, order_month
    FROM   v_orders_enriched
    WHERE  is_valid_sale AND n_items IS NOT NULL
), first_month AS (
    SELECT customer_unique_id, MIN(order_month) AS cohort_month
    FROM   customer_months
    GROUP  BY customer_unique_id
), activity AS (
    SELECT f.cohort_month,
           ((EXTRACT(YEAR  FROM m.order_month) - EXTRACT(YEAR  FROM f.cohort_month)) * 12
          +  EXTRACT(MONTH FROM m.order_month) - EXTRACT(MONTH FROM f.cohort_month))::int AS month_index,
           COUNT(DISTINCT m.customer_unique_id) AS active_customers
    FROM   customer_months m
    JOIN   first_month f USING (customer_unique_id)
    GROUP  BY 1, 2
), cohort_size AS (
    SELECT cohort_month, active_customers AS cohort_size
    FROM   activity
    WHERE  month_index = 0
)
SELECT a.cohort_month,
       s.cohort_size,
       a.month_index,
       a.active_customers,
       ROUND(100.0 * a.active_customers / s.cohort_size, 2) AS retention_pct
FROM   activity a
JOIN   cohort_size s USING (cohort_month)
WHERE  a.cohort_month BETWEEN DATE '2017-01-01' AND DATE '2018-02-01'   -- cohorts with >= 6 months of follow-up
  AND  a.month_index BETWEEN 0 AND 6
ORDER  BY a.cohort_month, a.month_index;


-- C4. RFM table (Recency, Frequency, Monetary) - one row per customer.
--     Used here for segmentation and exported in 09_export_marts.sql for Python / Power BI.
--     Note: ~97% of customers bought once, so quintiles on frequency would be meaningless;
--     frequency is scored with business rules instead (1 order / 2 orders / 3+).
CREATE OR REPLACE VIEW v_rfm AS
WITH snapshot AS (
    SELECT (MAX(order_purchase_timestamp)::date + 1) AS snapshot_date FROM orders
), base AS (
    SELECT customer_unique_id,
           MAX(order_purchase_timestamp)::date                    AS last_order_date,
           COUNT(*)                                               AS frequency,
           SUM(items_value)                                       AS monetary,
           (ARRAY_AGG(customer_state ORDER BY order_purchase_timestamp DESC))[1] AS customer_state
    FROM   v_orders_enriched
    WHERE  is_valid_sale AND n_items IS NOT NULL
    GROUP  BY customer_unique_id
), scored AS (
    SELECT b.*,
           (s.snapshot_date - b.last_order_date)                  AS recency_days,
           NTILE(5) OVER (ORDER BY (s.snapshot_date - b.last_order_date) DESC) AS r_score,  -- 5 = most recent
           CASE WHEN b.frequency = 1 THEN 1 WHEN b.frequency = 2 THEN 3 ELSE 5 END AS f_score,
           NTILE(5) OVER (ORDER BY b.monetary)                    AS m_score                -- 5 = highest spend
    FROM   base b
    CROSS  JOIN snapshot s
)
SELECT customer_unique_id,
       customer_state,
       last_order_date,
       recency_days,
       frequency,
       ROUND(monetary, 2) AS monetary,
       r_score, f_score, m_score,
       CASE WHEN frequency >= 2 AND r_score >= 4 THEN 'Champions'
            WHEN frequency >= 2                   THEN 'Repeat customers'
            WHEN m_score = 5                      THEN 'Big spenders (one-time)'
            WHEN r_score >= 4                     THEN 'Recent one-timers'
            WHEN r_score <= 2                     THEN 'Lapsed one-timers'
            ELSE                                       'Other one-timers'
       END AS segment
FROM   scored;

-- C4b. Segment summary: size and weight of each segment.
SELECT segment,
       COUNT(*)                                                    AS n_customers,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)          AS pct_customers,
       ROUND(AVG(monetary), 2)                                     AS avg_spend,
       ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS pct_revenue,
       ROUND(AVG(recency_days), 0)                                 AS avg_recency_days
FROM   v_rfm
GROUP  BY segment
ORDER  BY SUM(monetary) DESC;


-- C5. Customer value concentration: share of revenue by customer decile (decile 1 = top 10%).
WITH per_customer AS (
    SELECT customer_unique_id, SUM(items_value) AS revenue
    FROM   v_sales
    GROUP  BY customer_unique_id
), deciles AS (
    SELECT revenue, NTILE(10) OVER (ORDER BY revenue DESC) AS decile
    FROM   per_customer
)
SELECT decile,
       COUNT(*)                                                     AS n_customers,
       ROUND(SUM(revenue), 0)                                       AS revenue,
       ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1)   AS share_pct,
       ROUND(100.0 * SUM(SUM(revenue)) OVER (ORDER BY decile) / SUM(SUM(revenue)) OVER (), 1) AS cumulative_share_pct
FROM   deciles
GROUP  BY decile
ORDER  BY decile;


-- C6. Repeat rate by state (only states with at least 500 customers, to avoid noise).
WITH per_customer AS (
    SELECT customer_unique_id,
           (ARRAY_AGG(customer_state ORDER BY order_purchase_timestamp DESC))[1] AS customer_state,
           COUNT(*) AS n_orders
    FROM   v_sales
    GROUP  BY customer_unique_id
)
SELECT customer_state,
       COUNT(*)                                                          AS n_customers,
       ROUND(100.0 * COUNT(*) FILTER (WHERE n_orders > 1) / COUNT(*), 2) AS repeat_rate_pct
FROM   per_customer
GROUP  BY customer_state
HAVING COUNT(*) >= 500
ORDER  BY repeat_rate_pct DESC;
