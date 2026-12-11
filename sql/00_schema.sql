-- =============================================================================
-- 00_schema.sql
-- Creates the raw tables for the Olist Brazilian E-Commerce dataset (PostgreSQL).
--
-- Notes
--   * Primary keys are only defined where the source data guarantees uniqueness.
--     review_id is NOT unique in the source file, so order_reviews has no PK.
--   * Foreign keys and indexes are added AFTER loading (02_constraints_indexes.sql):
--     that way, any referential-integrity problem shows up as an explicit finding.
--   * The original column names "product_name_lenght" / "product_description_lenght"
--     contain a typo; here they are renamed to *_length.
-- =============================================================================

DROP TABLE IF EXISTS product_category_translation CASCADE;
DROP TABLE IF EXISTS geolocation        CASCADE;
DROP TABLE IF EXISTS order_reviews      CASCADE;
DROP TABLE IF EXISTS order_payments     CASCADE;
DROP TABLE IF EXISTS order_items        CASCADE;
DROP TABLE IF EXISTS orders             CASCADE;
DROP TABLE IF EXISTS products           CASCADE;
DROP TABLE IF EXISTS sellers            CASCADE;
DROP TABLE IF EXISTS customers          CASCADE;

CREATE TABLE customers (
    customer_id              TEXT PRIMARY KEY,   -- one id PER ORDER
    customer_unique_id       TEXT NOT NULL,      -- the real customer (can have many customer_id)
    customer_zip_code_prefix TEXT,
    customer_city            TEXT,
    customer_state           CHAR(2)
);

CREATE TABLE sellers (
    seller_id              TEXT PRIMARY KEY,
    seller_zip_code_prefix TEXT,
    seller_city            TEXT,
    seller_state           CHAR(2)
);

CREATE TABLE products (
    product_id                 TEXT PRIMARY KEY,
    product_category_name      TEXT,             -- Portuguese, may be NULL
    product_name_length        INTEGER,
    product_description_length INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           INTEGER,
    product_length_cm          INTEGER,
    product_height_cm          INTEGER,
    product_width_cm           INTEGER
);

CREATE TABLE product_category_translation (
    product_category_name         TEXT PRIMARY KEY,
    product_category_name_english TEXT
);

CREATE TABLE orders (
    order_id                      TEXT PRIMARY KEY,
    customer_id                   TEXT NOT NULL,
    order_status                  TEXT NOT NULL,
    order_purchase_timestamp      TIMESTAMP,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE order_items (
    order_id            TEXT NOT NULL,
    order_item_id       INTEGER NOT NULL,        -- 1..n position inside the order
    product_id          TEXT NOT NULL,
    seller_id           TEXT NOT NULL,
    shipping_limit_date TIMESTAMP,
    price               NUMERIC(10,2),
    freight_value       NUMERIC(10,2),
    PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE order_payments (
    order_id             TEXT NOT NULL,
    payment_sequential   INTEGER NOT NULL,
    payment_type         TEXT,
    payment_installments INTEGER,
    payment_value        NUMERIC(10,2),
    PRIMARY KEY (order_id, payment_sequential)
);

CREATE TABLE order_reviews (
    review_id               TEXT,                -- NOT unique in the source data
    order_id                TEXT NOT NULL,
    review_score            INTEGER,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);

CREATE TABLE geolocation (
    geolocation_zip_code_prefix TEXT,
    geolocation_lat             DOUBLE PRECISION,
    geolocation_lng             DOUBLE PRECISION,
    geolocation_city            TEXT,
    geolocation_state           CHAR(2)
);
