# E-commerce Analytics: Sales, Customers and Delivery Performance (Olist)

> End-to-end analysis of a Brazilian marketplace with **SQL** (PostgreSQL) and **Python** (pandas, scikit-learn).
> An **Excel** report and a **Power BI** dashboard are the next steps: see the [roadmap](#roadmap).

![Monthly revenue, orders and average order value](docs/figures/04_monthly_trends.png)

## Business problem

Olist is a marketplace that connects small sellers with customers across Brazil. Management needs to
understand **where growth comes from**, **how loyal customers are**, **which categories and sellers matter**
and **whether late deliveries damage customer satisfaction**.
The full list of questions is in [`docs/business_questions.md`](docs/business_questions.md).

## Key findings

Figures refer to valid sales between January 2017 and August 2018 (97,905 orders, about 13.45 million BRL of revenue). The full SQL comments are in [`docs/sql_findings.md`](docs/sql_findings.md).

**From the SQL analysis**

1. **Fast growth, now slowing.** Monthly revenue grew from about 120k BRL (Jan 2017) to 850k BRL (Aug 2018), with a Black Friday peak of 1.0 million in November 2017. January-August 2018 was 138% above the same period of 2017, driven almost entirely by order volume (+137%) while the average order value stayed stable (about 137 BRL); year-over-year growth fell from 166% in March to 49% in August.
2. **Revenue is concentrated.** 7 of 27 states generate 81.5% of revenue, and the top 10% of sellers generate 67.4%. Sellers in Sao Paulo account for 64.4% of revenue sold, so many orders travel long distances.
3. **Retention is the main weakness.** Only 3.0% of customers (2,874 of 94,703) buy more than once, and they bring just 5.6% of revenue. About 31% of repeat customers place their second order within a day, so genuine repeat purchase is even rarer; no monthly cohort exceeds 0.71% retention in any later month.
4. **Delivery drives satisfaction.** Delivered orders take 12.5 days on average (74% in carrier transit) and about 8% arrive late. Late orders average 2.57 stars against 4.30 for on-time orders, and the effect is strongest beyond 7 days (1.73 stars). Cross-state deliveries take 15.2 days against 7.9 within the same state. Still, two thirds of negative reviews come from on-time orders.

**From the Python analysis**

5. **A typical order is small, a few are very large.** The median order is 87 BRL against a mean of 137 BRL, and the top 1% of orders generate 11.5% of revenue.
6. **Value sits in one-time buyers.** K-Means on recency, frequency and spend finds four segments. One of them, high-spend one-time buyers, is 34.8% of customers but 61.6% of revenue; repeat buyers are 3.0% of customers and 5.6% of revenue.
7. **Late orders can be partly anticipated at purchase time.** A gradient-boosting model reaches ROC-AUC 0.73 (PR-AUC 0.16 vs 0.06 for a random model) on a time-based test set. Flagging the riskiest 10% of orders catches 30% of the late deliveries, 3.0 times better than random. The promised delivery window is by far the most important feature.
8. **Implications (hypotheses to test, not proven).** Offer a second-purchase incentive to high-value one-time buyers, test a free-shipping threshold (freight is 48.5% of the product value on orders under 50 BRL), and use the late-delivery risk score to trigger low-cost actions on the riskiest orders, with seller-quality programmes for the sellers with low ratings or high late rates.

## Selected figures

| Satisfaction vs delay | Late-delivery model |
|---|---|
| ![Review score by delivery delay](docs/figures/08_review_vs_delay.png) | ![Late orders caught vs orders flagged](docs/figures/15_gain_curve.png) |

## Dataset

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
(Kaggle): about 100k orders from 2016 to 2018 across 9 related tables (orders, items, payments, reviews,
customers, sellers, products, geolocation, category translation).
See [`data/README.md`](data/README.md) for the data model and download instructions.

## Tools and techniques

| Area | What I did |
|---|---|
| **SQL (PostgreSQL)** | Schema design, data-quality audit, views as a semantic layer, CTEs, window functions (`LAG`, `RANK`, `NTILE`), cohort retention, RFM, Pareto analysis, analysis-ready marts |
| **Python** | Cleaning and EDA with pandas, visualisation with matplotlib, K-Means segmentation and a late-delivery classification model with scikit-learn (time-based split, no data leakage, permutation importance) |
| **Excel** | _Coming soon_: formulas, pivot tables and a summary report |
| **Power BI** | _Coming soon_: data model, DAX measures and an interactive dashboard |

## Repository structure

```
├── sql/            # 10 numbered scripts: schema → load → quality → views → analysis → marts
├── notebooks/      # 01_cleaning_eda · 02_customer_segmentation · 03_late_delivery_model
├── docs/           # business questions, SQL findings and figures used in this README
└── data/           # raw/ (not committed) and processed/ (generated by SQL and notebooks)
```

## How to reproduce

Requirements: PostgreSQL 14 or later (developed on 16) and Python 3.10 or later.

```bash
git clone https://github.com/anastasiacama/olist-ecommerce-analytics.git
cd olist-ecommerce-analytics

python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

# 1. put the Kaggle CSVs in data/raw/ (see data/README.md)
# 2. build the database and the marts (run from the project root; details in sql/README.md)
createdb olist
psql -d olist -f sql/00_schema.sql
psql -d olist -f sql/01_load_data.sql
psql -d olist -f sql/02_constraints_indexes.sql
psql -d olist -f sql/04_base_views.sql
psql -d olist -f sql/06_customers_retention.sql
psql -d olist -f sql/09_export_marts.sql

# 3. run the notebooks in order
jupyter lab notebooks/
```

Scripts `03`, `05`, `07` and `08` contain the data-quality checks and the analysis queries; run them after `04_base_views.sql`.

## Methodology and definitions

* **Valid sale:** order status other than `canceled` / `unavailable`, with at least one item.
* **Revenue:** sum of item prices. **GMV:** price + freight.
* **Period:** trends use the complete months **Jan 2017 - Aug 2018**; Sep-Dec 2016 and Sep-Oct 2018 have very few orders.
* **Customer:** `customer_unique_id` (the `customer_id` column is generated per order).
* **Late delivery:** delivered after the estimated delivery date.
* **Late-delivery model:** trained on orders before April 2018 and tested on later orders; only information available at purchase time is used.
* **Data quality:** all checks and their findings are in [`sql/03_data_quality.sql`](sql/03_data_quality.sql).

## Roadmap

- [x] SQL: schema, data-quality audit, KPI / customer / product / logistics analysis, marts
- [x] Python: cleaning and EDA
- [x] Python: customer segmentation (K-Means on RFM)
- [x] Python: late-delivery prediction
- [ ] Excel: summary workbook with formulas, pivot tables and charts (in progress)
- [ ] Power BI: interactive dashboard (planned)

## Limitations

* The data covers only 2016-2018 and a single marketplace; results may not generalise to today.
* No cost or margin data: "revenue" is not profit.
* Review scores are only available for customers who chose to leave one (self-selection bias).
* About 97% of customers buy only once, so segments differ mostly in spend and time since purchase.
* The late-delivery rate is lower in the test period (6.0%) than in training (9.2%), so absolute precision is lower than it would be in training.
* The prediction model is a baseline built on purchase-time information, not a production system. It shows association, not causes.

## Author

**anastasiacama**

_Data: Olist, licensed CC BY-NC-SA 4.0. This is a personal portfolio project and is not affiliated with Olist._
