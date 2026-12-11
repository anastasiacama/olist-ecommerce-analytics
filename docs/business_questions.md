# Business questions

**Scenario.** I act as a data analyst for Olist, a Brazilian marketplace that connects small sellers
with customers across the country. Management wants to know where growth comes from, how loyal
customers are, which categories and sellers drive results, and whether delivery performance is hurting
customer satisfaction.

Each question below is answered with SQL first (reference in the second column) and then extended in
Python / Excel / Power BI where it adds value.

## 1. Sales performance

| # | Question | SQL | Follow-up |
|---|---|---|---|
| 1.1 | How are revenue, orders and average order value evolving, month over month and year over year? | `05` S1 | Power BI line chart + KPI cards |
| 1.2 | How concentrated is revenue by state? | `05` S3 | Power BI map / bar |
| 1.3 | When do customers buy (weekday, hour)? | `05` S4 | Power BI heat-map matrix |
| 1.4 | Which payment methods dominate, and how much do customers rely on instalments? | `05` S5 | Excel pivot |
| 1.5 | Does shipping cost discourage small orders? | `05` S7 | pandas |

## 2. Customers and retention

| # | Question | SQL | Follow-up |
|---|---|---|---|
| 2.1 | What share of customers buys more than once, and how much revenue do they bring? | `06` C1 | KPI in dashboard |
| 2.2 | How long does it take a repeat customer to come back? | `06` C2 | pandas distribution |
| 2.3 | How does retention evolve by acquisition cohort? | `06` C3 | Python / Power BI cohort heat-map |
| 2.4 | Which customer segments exist and how much are they worth? | `06` C4 | **ML: K-Means on RFM** |
| 2.5 | How concentrated is value among customers? | `06` C5 | Excel Pareto chart |

## 3. Products and sellers

| # | Question | SQL | Follow-up |
|---|---|---|---|
| 3.1 | Which categories generate most revenue, and which are growing fastest? | `07` P1-P3 | Power BI category page |
| 3.2 | How dependent is the marketplace on a few sellers? | `07` P4-P5 | Excel Pareto |
| 3.3 | Which high-revenue sellers have poor satisfaction or late deliveries? | `07` P6 | Action list for the seller-quality team |
| 3.4 | Is supply geographically balanced with demand? | `07` P7 | Power BI |

## 4. Delivery and satisfaction

| # | Question | SQL | Follow-up |
|---|---|---|---|
| 4.1 | Is delivery performance improving? What share of orders arrives late? | `08` L1 | Power BI |
| 4.2 | Which states have the worst delivery experience? | `08` L2 | Power BI map |
| 4.3 | Do late deliveries reduce review scores, and how much delay is too much? | `08` L3-L4 | **ML: predict late delivery / bad review** |
| 4.4 | Where is time lost: approval, seller handling or carrier transit? | `08` L5 | Excel waterfall |
| 4.5 | Which categories have the worst customer experience? | `08` L7 | Power BI |

## Data-quality questions (answered before everything else)

See `sql/03_data_quality.sql`: coverage of the period, order status, inconsistent timestamps, orders
without items/payments, payments vs items reconciliation, duplicate reviews, missing translations,
price outliers.

## Machine-learning questions

1. **Segmentation:** can customers be grouped into meaningful segments from RFM features (K-Means)?
   Do the clusters agree with the rule-based segments in `v_rfm`?
2. **Prediction:** given only information available at purchase time (price, freight, category, seller
   and customer state, estimated delivery time, weight...), can we predict whether an order will be
   delivered late? Which features matter most?
