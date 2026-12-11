-- =============================================================================
-- 08_logistics_satisfaction.sql
-- Business area 4: DELIVERY PERFORMANCE AND CUSTOMER SATISFACTION
-- Delivery metrics only make sense for delivered orders, so most queries filter on
--   order_status = 'delivered' AND order_delivered_customer_date IS NOT NULL
-- Reviews are first reduced to ONE score per order (v_order_review) to avoid duplicated rows.
-- =============================================================================


-- L1. Is delivery performance improving or getting worse over time?
SELECT order_month,
       COUNT(*)                                                                        AS n_delivered,
       ROUND(AVG(delivery_days)::numeric, 1)                                           AS avg_delivery_days,
       ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days)::numeric, 1)   AS median_delivery_days,
       ROUND(100.0 * AVG(is_late::int), 1)                                             AS late_pct,
       ROUND((AVG(delay_days) FILTER (WHERE is_late))::numeric, 1)                     AS avg_days_late_when_late
FROM   v_sales
WHERE  order_status = 'delivered'
  AND  order_delivered_customer_date IS NOT NULL
GROUP  BY order_month
ORDER  BY order_month;


-- L2. Which states have the worst delivery experience?  (at least 200 delivered orders)
WITH by_state AS (
    SELECT customer_state,
           COUNT(*)                                          AS n_delivered,
           AVG(delivery_days)                                AS avg_delivery_days,
           AVG(is_late::int)                                 AS late_rate,
           SUM(freight_value) / SUM(items_value)             AS freight_ratio
    FROM   v_sales
    WHERE  order_status = 'delivered'
      AND  order_delivered_customer_date IS NOT NULL
    GROUP  BY customer_state
    HAVING COUNT(*) >= 200
)
SELECT customer_state,
       n_delivered,
       ROUND(avg_delivery_days::numeric, 1)        AS avg_delivery_days,
       ROUND(100.0 * late_rate::numeric, 1)        AS late_pct,
       ROUND(100.0 * freight_ratio::numeric, 1)    AS freight_pct_of_price,
       RANK() OVER (ORDER BY avg_delivery_days DESC) AS slowest_rank
FROM   by_state
ORDER  BY slowest_rank;


-- L3. Do late deliveries hurt satisfaction?  Review score for on-time vs late orders.
SELECT CASE WHEN s.is_late THEN 'late' ELSE 'on time / early' END       AS delivery_outcome,
       COUNT(*)                                                         AS n_reviewed_orders,
       ROUND(AVG(r.review_score), 2)                                    AS avg_review_score,
       ROUND(100.0 * AVG((r.review_score <= 2)::int), 1)                AS pct_negative_1_2_stars,
       ROUND(100.0 * AVG((r.review_score >= 4.5)::int), 1)              AS pct_top_5_stars
FROM   v_sales s
JOIN   v_order_review r ON r.order_id = s.order_id
WHERE  s.order_status = 'delivered'
  AND  s.order_delivered_customer_date IS NOT NULL
GROUP  BY 1
ORDER  BY 1;


-- L4. How much delay is too much?  Review score by size of the delay.
SELECT CASE WHEN s.delay_days <= 0 THEN '0. on time or early'
            WHEN s.delay_days <= 3 THEN '1. up to 3 days late'
            WHEN s.delay_days <= 7 THEN '2. 3-7 days late'
            ELSE                        '3. more than 7 days late' END   AS delay_bucket,
       COUNT(*)                                                         AS n_orders,
       ROUND(AVG(r.review_score), 2)                                    AS avg_review_score,
       ROUND(100.0 * AVG((r.review_score <= 2)::int), 1)                AS pct_negative_1_2_stars
FROM   v_sales s
JOIN   v_order_review r ON r.order_id = s.order_id
WHERE  s.order_status = 'delivered'
  AND  s.order_delivered_customer_date IS NOT NULL
GROUP  BY 1
ORDER  BY 1;


-- L4b. Reverse question: of all negative reviews (1-2 stars), what share involved a late delivery?
SELECT COUNT(*)                                                    AS n_negative_reviews,
       COUNT(*) FILTER (WHERE s.is_late)                           AS of_which_late,
       ROUND(100.0 * COUNT(*) FILTER (WHERE s.is_late) / COUNT(*), 1) AS pct_late
FROM   v_sales s
JOIN   v_order_review r ON r.order_id = s.order_id
WHERE  s.order_status = 'delivered'
  AND  s.order_delivered_customer_date IS NOT NULL
  AND  r.review_score <= 2;


-- L5. Where is time lost?  Average duration of each stage of the order journey (days).
--     approval  : purchase -> payment approved
--     handling  : approved -> handed to the carrier (seller side)
--     transit   : carrier  -> customer (logistics side)
SELECT COUNT(*) AS n_delivered,
       ROUND(AVG(EXTRACT(EPOCH FROM (order_approved_at             - order_purchase_timestamp))      / 86400.0)::numeric, 2) AS avg_approval_days,
       ROUND(AVG(EXTRACT(EPOCH FROM (order_delivered_carrier_date  - order_approved_at))             / 86400.0)::numeric, 2) AS avg_handling_days,
       ROUND(AVG(EXTRACT(EPOCH FROM (order_delivered_customer_date - order_delivered_carrier_date))  / 86400.0)::numeric, 2) AS avg_transit_days,
       ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM (order_delivered_carrier_date  - order_approved_at))            / 86400.0)::numeric, 2) AS median_handling_days,
       ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM (order_delivered_customer_date - order_delivered_carrier_date)) / 86400.0)::numeric, 2) AS median_transit_days
FROM   v_sales
WHERE  order_status = 'delivered'
  AND  order_delivered_customer_date IS NOT NULL
  AND  order_delivered_carrier_date  IS NOT NULL
  AND  order_approved_at             IS NOT NULL;


-- L6. Does distance matter?  Same-state vs cross-state delivery (single-seller orders only,
--     otherwise it would be unclear which seller the delivery time refers to).
WITH single_seller AS (
    SELECT s.order_id,
           s.customer_state,
           MIN(sl.seller_state)    AS seller_state,
           MIN(s.delivery_days)    AS delivery_days,
           BOOL_OR(s.is_late)      AS is_late
    FROM   v_sales s
    JOIN   order_items i ON i.order_id  = s.order_id
    JOIN   sellers sl    ON sl.seller_id = i.seller_id
    WHERE  s.n_sellers = 1
      AND  s.order_status = 'delivered'
      AND  s.order_delivered_customer_date IS NOT NULL
    GROUP  BY s.order_id, s.customer_state
)
SELECT CASE WHEN seller_state = customer_state THEN 'same state' ELSE 'different state' END AS route,
       COUNT(*)                                          AS n_orders,
       ROUND(AVG(delivery_days)::numeric, 1)             AS avg_delivery_days,
       ROUND(100.0 * AVG(is_late::int), 1)               AS late_pct
FROM   single_seller
GROUP  BY 1
ORDER  BY 1;


-- L7. Categories with the worst customer experience (at least 200 reviewed orders).
WITH order_category AS (
    SELECT DISTINCT i.order_id, i.category
    FROM   v_items_enriched i
    JOIN   v_sales s ON s.order_id = i.order_id
)
SELECT oc.category,
       COUNT(*)                                          AS n_reviewed_orders,
       ROUND(AVG(r.review_score), 2)                     AS avg_review_score,
       ROUND(100.0 * AVG((r.review_score <= 2)::int), 1) AS pct_negative_1_2_stars,
       ROUND(100.0 * AVG(s.is_late::int), 1)             AS late_pct
FROM   order_category oc
JOIN   v_sales s        ON s.order_id = oc.order_id
JOIN   v_order_review r ON r.order_id = oc.order_id
GROUP  BY oc.category
HAVING COUNT(*) >= 200
ORDER  BY avg_review_score ASC
LIMIT  15;
