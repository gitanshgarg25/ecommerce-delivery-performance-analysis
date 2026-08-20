-- =========================================================
-- E-Commerce Order & Delivery Performance Analysis
-- Data Model — Brazilian E-Commerce Public Dataset (Olist)
-- =========================================================

CREATE TABLE customers (
    customer_id               TEXT PRIMARY KEY,
    customer_unique_id         TEXT,
    customer_zip_code_prefix     TEXT,
    customer_city               TEXT,
    customer_state               TEXT
);

CREATE TABLE sellers (
    seller_id                 TEXT PRIMARY KEY,
    seller_zip_code_prefix       TEXT,
    seller_city                 TEXT,
    seller_state                 TEXT
);

CREATE TABLE orders (
    order_id                    TEXT PRIMARY KEY,
    customer_id                  TEXT,
    order_status                  TEXT,
    order_purchase_timestamp        TEXT,
    order_approved_at              TEXT,
    order_delivered_carrier_date     TEXT,
    order_delivered_customer_date     TEXT,
    order_estimated_delivery_date     TEXT,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

CREATE TABLE order_items (
    order_id                TEXT,
    order_item_id             INTEGER,
    product_id                 TEXT,
    seller_id                   TEXT,
    shipping_limit_date          TEXT,
    price                       REAL,
    freight_value                 REAL,
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (seller_id) REFERENCES sellers(seller_id)
);

CREATE TABLE order_reviews (
    review_id                TEXT,
    order_id                   TEXT,
    review_score                 INTEGER,
    review_comment_title           TEXT,
    review_comment_message          TEXT,
    review_creation_date            TEXT,
    review_answer_timestamp          TEXT,
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
);
