# SQL findings

Comments on the results of the SQL scripts, one section per script. Each row answers the question of the same number in the script.
Unless stated otherwise, figures refer to **valid sales** between **January 2017 and August 2018** (view `v_sales`; see the definitions in the main [README](../README.md)).

## 1. Data quality (`sql/03_data_quality.sql`)

| # | Question | Finding |
|---|---|---|
| D1 | Which period does the data cover, and which months are reliable? | The first months are very sparse: 4 orders in Sep 2016, 324 in Oct 2016 and 1 in Dec 2016, then 800 in Jan 2017, 1,780 in Feb 2017 and 2,682 in Mar 2017. The last two months of the data (Sep-Oct 2018) also have only a handful of orders. Trends therefore use the complete months Jan 2017 - Aug 2018. |
| D2 | Order status distribution: which statuses count as a "real" sale? | 97.02% of orders are delivered. Orders still in progress (shipped, processing, invoiced, created, approved) are 1.74% (1.11 + 0.32 + 0.30 + 0.01 + 0.00). Only canceled and unavailable orders (0.63% + 0.61% = 1.24%) are not counted as sales. |
| D3 | NULL audit on the order timestamps, split by status. | Delivered orders should have every timestamp, but a few are missing: 14 without approval date, 2 without carrier date and 8 without delivery date. |
| D4 | Logical inconsistencies in the order timeline. | Many orders are handed to the carrier before the recorded approval date, which is probably a system artefact with no effect on the analysis. 23 orders are delivered before the carrier handover, which makes no sense, and the 8 delivered orders without a delivery date may be missing registrations. The counts are tiny compared with about 97,000 orders, so these rows are left in the data. |
| D5 | Orders without items, and orders without payments. | Orders without items have no revenue, which is why `v_sales` excludes them. Orders without a review are normal: not every customer leaves one. |
| D6 | `customer_id` vs `customer_unique_id`. | `customer_id` is generated for every order, so it counts more customers than `customer_unique_id`, which identifies the real person. All customer analyses use `customer_unique_id`. |
| D7 | Do payments reconcile with items? (item price + freight vs sum of payments) | 0.26% of orders do not reconcile (260 of 98,665), which discounts vouchers or rounding can explain. The share is low enough to use payment data. |
| D8 | Several reviews for the same order? | `review_id` is not unique and an order can have more than one review, so reviews are averaged per order (view `v_order_review`) to avoid duplicating orders in joins. |
| D9 | Products: missing category and categories without an English translation. | A few categories have no English translation. The analysis falls back to the Portuguese name with `COALESCE` (and to `unknown` when the category is missing). |
| D10 | Outliers: price and freight distribution (percentiles) to spot suspicious values. | Prices and order values have a long right tail: a few very large orders sit far above the 99th percentile. They are genuine sales, so they are kept; charts use capped or logarithmic scales (see notebook 01). |
| D11 | Payment types and installments sanity check. | Payment types and installment counts are plausible (installments start at 1). A few payments of zero value remain unexplained; they do not affect the revenue metric, which is based on item prices. |

## 2. Sales performance (`sql/05_sales_kpis.sql`)

| # | Question | Finding |
|---|---|---|
| S1 | How are revenue, orders and average order value evolving, month over month and year over year? | Monthly revenue grew from about 120k BRL in January 2017 to 850k BRL in August 2018, with a peak of 1.0 million BRL in November 2017 (Black Friday). Comparing January-August 2018 with the same period of 2017, revenue grew 138%, driven almost entirely by order volume (+137%), while the average order value stayed stable (about 137 BRL). Growth slows in 2018: the year-over-year rate falls from 166% in March to 49% in August. |
| S3 | Where does the money come from? | Revenue roughly follows an 80/20 rule: 7 of 27 states (26%) generate 81.5% of revenue. |
| S4 | When do customers buy? | 77% of orders are placed on weekdays; Monday is the busiest day (16.3% of orders) and Saturday the quietest (11.0%). Demand is spread across the day: 82% of orders arrive between 10:00 and 22:59, with the busiest hour at 16:00 (6.7%). Sunday evening is the main exception: it is the strongest Sunday slot, unlike other days where afternoons dominate, while Friday evenings are the weakest weekday evenings. Campaigns and customer-support staffing can be planned around these patterns. |
| S5 | Which payment methods are used, and how much do customers rely on instalments? | Credit cards dominate: 78.5% of payment value (used in 77% of orders) with 3.5 instalments on average, followed by boleto (bank slip) with 18.0% of value. Order shares add up to 102% because some orders combine several payment methods. |
| S6 | Basket size: how many items per order, and how does it affect order value? | 90.1% of orders contain a single item. Orders with 2 and with 3 or more items are worth 174 and 301 BRL on average, against 130 BRL for single-item orders, which points to an upsell / cross-sell opportunity. |
| S7 | Is shipping a barrier? | Freight equals 48.5% of product value on orders under 50 BRL and 25.4% on orders of 50-100 BRL, falling to 9.0% above 200 BRL. With 58% of orders below 100 BRL, shipping cost is a likely friction point; a free-shipping threshold or bundle offers could be tested (part of the effect is mechanical, because freight has a fixed per-shipment component). |

## 3. Customers and retention (`sql/06_customers_retention.sql`)

| # | Question | Finding |
|---|---|---|
| C1 | How many customers come back? | Only 3.03% of customers (2,874 of 94,703) place more than one order, and they account for just 5.6% of revenue. Growth is driven by acquiring new customers, not by repeat purchases. |
| C2 | How long does it take a repeat customer to place the second order? | About 31% of repeat customers place their second order within a day of the first (probably split orders), so genuine repeat purchase is even rarer. |
| C3 | Cohort retention: for customers whose first purchase was in month X, what percentage buys again 1, 2, ... 6 months later? | Across 14 monthly cohorts (Jan 2017 - Feb 2018), only 0.48% of customers buy again the following month and roughly 0.2-0.4% in each of months 2-6; no cohort exceeds 0.71% in any month. Customers overwhelmingly buy once and do not return within six months. |
| C4 | RFM table (Recency, Frequency, Monetary) and segment summary. | The 18.5% of customers who made a single high-value purchase generate 52.3% of revenue, while repeat customers and "champions" together are only 5.6% of revenue. |
| C5 | Customer value concentration: share of revenue by customer decile. | The top 10% of customers by spend generate 41.1% of revenue and the top 50% account for 83.3%. Value is concentrated, but less extremely than in a classic 80/20 pattern. |
| C6 | Repeat rate by state. | Repeat rates are low everywhere (1.7%-3.4% among states with 500+ customers) and lowest in the North and North-East; differences are small and based on few customers, so they are only indicative. |

## 4. Products and sellers (`sql/07_products_sellers.sql`)

| # | Question | Finding |
|---|---|---|
| P1 | Top 15 categories: revenue, share, price level, freight burden and satisfaction. | No single category dominates: health_beauty (9.3%), watches_gifts (8.9%) and bed_bath_table (7.7%) lead, and the top 5 account for 39.9% of revenue. watches_gifts has the highest average price (200 BRL) and the lowest freight burden (8.4% of price), while furniture_decor (23.7%), housewares (23.2%) and office_furniture (25.0%) pay the most for shipping. office_furniture also has the lowest rating among the top 15 categories (3.49).* |
| P2 | Pareto on categories: how many categories generate 80% of revenue? | 17 of 74 categories (23%) generate about 80% of revenue. |
| P3 | Which categories are growing fastest? (Jan-Aug 2017 vs Jan-Aug 2018) | 13 of the 33 categories analysed grew faster than the marketplace (+138%), led by home appliances, baby, stationery and watches_gifts (+243%). health_beauty and watches_gifts alone added about 1.0M BRL, roughly a quarter of the total increase, while cool_stuff stalled (+8.9%) despite being a top-10 category. |
| P4 | Top 20 sellers by revenue, with quality indicators. | The 20 largest sellers alone account for 21% of revenue, and 15 of them are based in Sao Paulo. |
| P5 | Seller concentration: what share of revenue comes from the top 10% of sellers? | The top 10% of sellers (303 of about 3,000) generate 67.4% of revenue and the top 20% generate 82.5%; the bottom half contributes just 3.3%. |
| P6 | Sellers to watch: top-quartile revenue but poor customer satisfaction or slow delivery. | 13 high-revenue sellers (4.3% of revenue) combine large volumes with low ratings (below 3.5) or high late-delivery rates (above 15%), for example an SP seller with 982 orders rated 3.49 and an MA seller with 392 orders and 23% late deliveries. They are a priority list for seller-quality programmes. |
| P7 | Supply vs demand by state: is the marketplace too dependent on a few seller states? | SP sellers account for 64.4% of revenue sold while SP customers make up only 38.3% of purchases; six South and South-East states supply 94.7% of revenue and five states have no sellers with sales. Many orders therefore likely travel long distances (tested in the logistics analysis). |

\* In P1 the review score is averaged over the items sold, while in L7 it is averaged over reviewed orders, so the same category can show slightly different values (office_furniture: 3.49 in P1, 3.62 in L7).

## 5. Logistics and satisfaction (`sql/08_logistics_satisfaction.sql`)

| # | Question | Finding |
|---|---|---|
| L1 | Is delivery performance improving or getting worse over time? | The late-delivery rate is volatile: 14.3% in Nov 2017 (Black Friday volumes), then 16.0% and 21.4% in Feb-Mar 2018, before falling to 1.4-10.4% in Jun-Aug 2018 as the average delivery time dropped from 16.9 to 7.7 days. The most recent months should be read with caution, because slow orders may not have been delivered yet. |
| L2 | Which states have the worst delivery experience? (at least 200 delivered orders) | Average delivery time ranges from 8.7 days in Sao Paulo to 21-25 days in AL, PA, MA, SE and CE, and freight reaches up to 26% of product price (13.9% in SP). RJ, the second-largest market, has a 13.5% late rate (SP: 5.9%) and accounts for roughly one fifth of late orders with about 13% of deliveries. |
| L3 | Do late deliveries hurt satisfaction? Review score for on-time vs late orders. | Late orders average 2.57 stars against 4.30 for on-time orders (54% vs 9% negative reviews). |
| L4 | How much delay is too much? Review score by size of the delay. | The effect is non-linear: up to 3 days late the average score is 3.77, but it falls to 2.32 for 3-7 days and 1.73 beyond 7 days (78% negative reviews); 42% of late orders are more than 7 days late. |
| L4b | Of all negative reviews (1-2 stars), what share involved a late delivery? | Only 34% of negative reviews involve a late delivery; two thirds come from on-time orders, so product and seller quality matter too. |
| L5 | Where is time lost? Average duration of each stage of the order journey. | Delivered orders take 12.5 days on average from purchase to delivery: 74% is carrier transit (9.3 days), 22% seller handling (2.8 days) and 3% payment approval (0.4 days). About 8% of delivered orders arrive after the estimated date. |
| L6 | Does distance matter? Same-state vs cross-state delivery (single-seller orders only). | Cross-state deliveries take 15.2 days against 7.9 within the same state and are 1.5 times more likely to be late (9.4% vs 6.1%); 64% of single-seller orders cross state lines. |
| L7 | Categories with the worst customer experience (at least 200 reviewed orders). | office_furniture (3.62 stars, 22.4% negative) and audio (3.84) have the lowest ratings; by volume, bed_bath_table (about 1,500 negative reviews) and furniture_decor (about 1,000) generate the most unhappy customers. The late rate of office_furniture (9.0%) is close to the average, so delays do not explain its low rating. |
