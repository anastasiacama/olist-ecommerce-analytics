-- =============================================================================
-- 02_constraints_indexes.sql
-- Adds foreign keys and indexes AFTER the data is loaded.
-- If a foreign key fails, the error message tells you which rows are orphaned.
-- 
-- Note: product_category_translation is deliberately NOT referenced by a FK: a couple
-- of Portuguese categories in `products` have no English translation.
-- =============================================================================

ALTER TABLE orders         ADD CONSTRAINT fk_orders_customer   FOREIGN KEY (customer_id) REFERENCES customers (customer_id);
ALTER TABLE order_items    ADD CONSTRAINT fk_items_order       FOREIGN KEY (order_id)    REFERENCES orders (order_id);
ALTER TABLE order_items    ADD CONSTRAINT fk_items_product     FOREIGN KEY (product_id)  REFERENCES products (product_id);
ALTER TABLE order_items    ADD CONSTRAINT fk_items_seller      FOREIGN KEY (seller_id)   REFERENCES sellers (seller_id);
ALTER TABLE order_payments ADD CONSTRAINT fk_payments_order    FOREIGN KEY (order_id)    REFERENCES orders (order_id);
ALTER TABLE order_reviews  ADD CONSTRAINT fk_reviews_order     FOREIGN KEY (order_id)    REFERENCES orders (order_id);

-- Indexes on the columns 
CREATE INDEX idx_orders_customer     ON orders (customer_id);
CREATE INDEX idx_orders_purchase_ts  ON orders (order_purchase_timestamp);
CREATE INDEX idx_orders_status       ON orders (order_status);
CREATE INDEX idx_items_product       ON order_items (product_id);
CREATE INDEX idx_items_seller        ON order_items (seller_id);
CREATE INDEX idx_customers_unique    ON customers (customer_unique_id);
CREATE INDEX idx_reviews_order       ON order_reviews (order_id);
CREATE INDEX idx_payments_order      ON order_payments (order_id);

-- Re-reads the tables and updates their statistics
ANALYZE;
