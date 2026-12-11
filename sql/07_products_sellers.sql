-- =============================================================================
-- 07_products_sellers.sql
-- Business area 3: PRODUCTS, CATEGORIES AND SELLERS
-- Population: v_sales (valid sales, complete months)
-- =============================================================================


-- P1. Top 15 categories: revenue, share, price level, freight burden and satisfaction.
SELECT i.category,
       COUNT(*)                                              AS items_sold,
       ROUND(SUM(i.price), 0)                                AS revenue,
       ROUND(100.0 * SUM(i.price) / SUM(SUM(i.price)) OVER (), 1) AS share_pct,
       ROUND(AVG(i.price), 2)                                AS avg_price,
       ROUND(100.0 * SUM(i.freight_value) / SUM(i.price), 1) AS freight_pct_of_price,
       ROUND(AVG(r.review_score), 2)                         AS avg_review_score
FROM   v_items_enriched i
JOIN   v_sales s             ON s.order_id = i.order_id
LEFT   JOIN v_order_review r ON r.order_id = i.order_id
GROUP  BY i.category
ORDER  BY revenue DESC
LIMIT  15;


-- P2. Pareto on categories: how many categories generate 80% of revenue?
WITH by_cat AS (
    SELECT i.category, SUM(i.price) AS revenue
    FROM   v_items_enriched i
    JOIN   v_sales s ON s.order_id = i.order_id
    GROUP  BY i.category
), ranked AS (
    SELECT category,
           revenue,
           RANK() OVER (ORDER BY revenue DESC)                                   AS revenue_rank,
           100.0 * SUM(revenue) OVER (ORDER BY revenue DESC) / SUM(revenue) OVER () AS cumulative_pct
    FROM   by_cat
)
SELECT category,
       revenue_rank,
       ROUND(revenue, 0)       AS revenue,
       ROUND(cumulative_pct, 1) AS cumulative_pct,
       (cumulative_pct <= 80)  AS within_top_80pct
FROM   ranked
ORDER  BY revenue_rank;


-- P3. Which categories are growing fastest?  Jan-Aug 2017 vs Jan-Aug 2018
--     (same months in both years, so the comparison is fair).
--     Categories with less than 10,000 revenue in 2017 are ignored: growth on a tiny base is noise.
WITH cat_year AS (
    SELECT i.category,
           EXTRACT(YEAR FROM s.order_month)::int AS yr,
           SUM(i.price)                          AS revenue
    FROM   v_items_enriched i
    JOIN   v_sales s ON s.order_id = i.order_id
    WHERE  EXTRACT(MONTH FROM s.order_month) <= 8
    GROUP  BY i.category, EXTRACT(YEAR FROM s.order_month)
)
SELECT category,
       ROUND(SUM(revenue) FILTER (WHERE yr = 2017), 0) AS revenue_2017,
       ROUND(SUM(revenue) FILTER (WHERE yr = 2018), 0) AS revenue_2018,
       ROUND(100.0 * (SUM(revenue) FILTER (WHERE yr = 2018) - SUM(revenue) FILTER (WHERE yr = 2017))
                   / NULLIF(SUM(revenue) FILTER (WHERE yr = 2017), 0), 1) AS growth_pct
FROM   cat_year
GROUP  BY category
HAVING SUM(revenue) FILTER (WHERE yr = 2017) >= 10000
ORDER  BY growth_pct DESC NULLS LAST;


-- P4. Top 20 sellers by revenue, with quality indicators.
--     Built on a seller-order table to avoid counting an order twice when it has several items.
WITH seller_orders AS (
    SELECT i.seller_id, i.order_id, SUM(i.price) AS revenue
    FROM   order_items i
    JOIN   v_sales s ON s.order_id = i.order_id
    GROUP  BY i.seller_id, i.order_id
)
SELECT RANK() OVER (ORDER BY SUM(so.revenue) DESC)                 AS revenue_rank,
       so.seller_id,
       sl.seller_state,
       COUNT(*)                                                    AS n_orders,
       ROUND(SUM(so.revenue), 0)                                   AS revenue,
       ROUND(AVG(r.review_score), 2)                               AS avg_review_score,
       ROUND(100.0 * AVG(s.is_late::int), 1)                       AS late_delivery_pct   -- delivered orders only
FROM   seller_orders so
JOIN   sellers sl            ON sl.seller_id = so.seller_id
JOIN   v_sales s             ON s.order_id   = so.order_id
LEFT   JOIN v_order_review r ON r.order_id   = so.order_id
GROUP  BY so.seller_id, sl.seller_state
ORDER  BY revenue DESC
LIMIT  20;


-- P5. Seller concentration: what share of revenue comes from the top 10% of sellers?
WITH seller_revenue AS (
    SELECT i.seller_id, SUM(i.price) AS revenue
    FROM   order_items i
    JOIN   v_sales s ON s.order_id = i.order_id
    GROUP  BY i.seller_id
), deciles AS (
    SELECT revenue, NTILE(10) OVER (ORDER BY revenue DESC) AS decile
    FROM   seller_revenue
)
SELECT decile,
       COUNT(*)                                                     AS n_sellers,
       ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1)   AS share_pct,
       ROUND(100.0 * SUM(SUM(revenue)) OVER (ORDER BY decile) / SUM(SUM(revenue)) OVER (), 1) AS cumulative_share_pct
FROM   deciles
GROUP  BY decile
ORDER  BY decile;


-- P6. Sellers to watch: top-quartile revenue BUT poor customer satisfaction or slow delivery.
--     (at least 30 orders, so the averages are meaningful)
WITH seller_orders AS (
    SELECT i.seller_id, i.order_id, SUM(i.price) AS revenue
    FROM   order_items i
    JOIN   v_sales s ON s.order_id = i.order_id
    GROUP  BY i.seller_id, i.order_id
), seller_kpi AS (
    SELECT so.seller_id,
           COUNT(*)                         AS n_orders,
           SUM(so.revenue)                  AS revenue,
           AVG(r.review_score)              AS avg_review_score,
           AVG(s.is_late::int)              AS late_rate
    FROM   seller_orders so
    JOIN   v_sales s             ON s.order_id = so.order_id
    LEFT   JOIN v_order_review r ON r.order_id = so.order_id
    GROUP  BY so.seller_id
    HAVING COUNT(*) >= 30
), quartiles AS (
    SELECT *, NTILE(4) OVER (ORDER BY revenue DESC) AS revenue_quartile
    FROM   seller_kpi
)
SELECT q.seller_id,
       sl.seller_state,
       q.n_orders,
       ROUND(q.revenue, 0)               AS revenue,
       ROUND(q.avg_review_score, 2)      AS avg_review_score,
       ROUND(100.0 * q.late_rate, 1)     AS late_delivery_pct
FROM   quartiles q
JOIN   sellers sl ON sl.seller_id = q.seller_id
WHERE  q.revenue_quartile = 1
  AND (q.avg_review_score < 3.5 OR q.late_rate > 0.15)
ORDER  BY q.revenue DESC;


-- P7. Supply vs demand by state: is the marketplace too dependent on a few seller states?
WITH supply AS (
    SELECT i.seller_state AS state, SUM(i.price) AS revenue_sold
    FROM   v_items_enriched i
    JOIN   v_sales s ON s.order_id = i.order_id
    GROUP  BY i.seller_state
), demand AS (
    SELECT customer_state AS state, SUM(items_value) AS revenue_bought
    FROM   v_sales
    GROUP  BY customer_state
)
SELECT COALESCE(sp.state, d.state)                                          AS state,
       ROUND(100.0 * sp.revenue_sold   / SUM(sp.revenue_sold)   OVER (), 1) AS pct_of_revenue_sold_from_state,
       ROUND(100.0 * d.revenue_bought  / SUM(d.revenue_bought)  OVER (), 1) AS pct_of_revenue_bought_in_state
FROM   supply sp
FULL   JOIN demand d ON d.state = sp.state
ORDER  BY sp.revenue_sold DESC NULLS LAST;
