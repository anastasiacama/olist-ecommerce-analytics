# Data

Raw data is **not** committed to the repository (size and licence). To reproduce the project:

1. Download the [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) from Kaggle (CC BY-NC-SA 4.0).
2. Unzip the 9 CSV files into `data/raw/`:

```
data/raw/
├── olist_customers_dataset.csv
├── olist_geolocation_dataset.csv
├── olist_order_items_dataset.csv
├── olist_order_payments_dataset.csv
├── olist_order_reviews_dataset.csv
├── olist_orders_dataset.csv
├── olist_products_dataset.csv
├── olist_sellers_dataset.csv
└── product_category_name_translation.csv
```

3. Follow sql/README.md. The SQL scripts write mart_*.csv to data/processed/; notebooks 01 and 02 add orders_clean.csv and customers_clusters.csv.

## Data model

```
customers 1──* orders 1──* order_items *──1 products *──0..1 product_category_translation
                 │  │            └──*──1 sellers
                 │  └──* order_payments
                 └──* order_reviews
```

`customer_id` is generated **per order**; the real customer is `customer_unique_id`.
