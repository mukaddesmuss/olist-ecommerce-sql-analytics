/* =============================================================
   Project : E-Commerce Sales & Customer Analytics (Olist)
   Script  : 01_database_schema.sql
   Purpose : Create the database, staging schema and 8 typed tables.
   Note    : Safe to re-run (tables are dropped and recreated).
             Foreign keys are added in 02 after the data is loaded.
   ============================================================= */

IF DB_ID(N'OlistEcommerce') IS NULL
    CREATE DATABASE OlistEcommerce;
GO

USE OlistEcommerce;
GO

-- Drop children before parents so foreign keys do not block the drop.
DROP TABLE IF EXISTS dbo.order_items;
DROP TABLE IF EXISTS dbo.order_payments;
DROP TABLE IF EXISTS dbo.order_reviews;
DROP TABLE IF EXISTS dbo.orders;
DROP TABLE IF EXISTS dbo.customers;
DROP TABLE IF EXISTS dbo.products;
DROP TABLE IF EXISTS dbo.sellers;
DROP TABLE IF EXISTS dbo.category_translation;
GO

-- One row per customer record attached to an order.
-- customer_unique_id identifies the actual person.
CREATE TABLE dbo.customers (
    customer_id              CHAR(32)      NOT NULL,
    customer_unique_id       CHAR(32)      NOT NULL,
    customer_zip_code_prefix CHAR(5)       NULL,
    customer_city            NVARCHAR(100) NULL,
    customer_state           CHAR(2)       NULL,
    CONSTRAINT PK_customers PRIMARY KEY (customer_id)
);

-- One row per order.
CREATE TABLE dbo.orders (
    order_id                      CHAR(32)     NOT NULL,
    customer_id                   CHAR(32)     NOT NULL,
    order_status                  VARCHAR(20)  NOT NULL,
    order_purchase_timestamp      DATETIME2(0) NOT NULL,
    order_approved_at             DATETIME2(0) NULL,
    order_delivered_carrier_date  DATETIME2(0) NULL,
    order_delivered_customer_date DATETIME2(0) NULL,
    order_estimated_delivery_date DATETIME2(0) NULL,
    CONSTRAINT PK_orders PRIMARY KEY (order_id)
);

-- One row per item line in an order.
CREATE TABLE dbo.order_items (
    order_id            CHAR(32)      NOT NULL,
    order_item_id       INT           NOT NULL,
    product_id          CHAR(32)      NOT NULL,
    seller_id           CHAR(32)      NOT NULL,
    shipping_limit_date DATETIME2(0)  NULL,
    price               DECIMAL(10,2) NOT NULL,
    freight_value       DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_order_items PRIMARY KEY (order_id, order_item_id)
);

-- One row per payment on an order.
CREATE TABLE dbo.order_payments (
    order_id             CHAR(32)      NOT NULL,
    payment_sequential   INT           NOT NULL,
    payment_type         VARCHAR(20)   NOT NULL,
    payment_installments INT           NOT NULL,
    payment_value        DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_order_payments PRIMARY KEY (order_id, payment_sequential)
);

-- One row per review of an order.
CREATE TABLE dbo.order_reviews (
    review_id               CHAR(32)      NOT NULL,
    order_id                CHAR(32)      NOT NULL,
    review_score            TINYINT       NOT NULL,
    review_comment_title    NVARCHAR(100) NULL,
    review_comment_message  NVARCHAR(MAX) NULL,
    review_creation_date    DATETIME2(0)  NULL,
    review_answer_timestamp DATETIME2(0)  NULL,
    CONSTRAINT PK_order_reviews PRIMARY KEY (review_id, order_id),
    CONSTRAINT CK_order_reviews_score CHECK (review_score BETWEEN 1 AND 5)
);

-- One row per product.
-- "lenght" is misspelled in the source file; kept as is for import.
CREATE TABLE dbo.products (
    product_id                 CHAR(32)      NOT NULL,
    product_category_name      NVARCHAR(100) NULL,
    product_name_lenght        INT           NULL,
    product_description_lenght INT           NULL,
    product_photos_qty         INT           NULL,
    product_weight_g           INT           NULL,
    product_length_cm          INT           NULL,
    product_height_cm          INT           NULL,
    product_width_cm           INT           NULL,
    CONSTRAINT PK_products PRIMARY KEY (product_id)
);

-- One row per seller.
CREATE TABLE dbo.sellers (
    seller_id              CHAR(32)      NOT NULL,
    seller_zip_code_prefix CHAR(5)       NULL,
    seller_city            NVARCHAR(100) NULL,
    seller_state           CHAR(2)       NULL,
    CONSTRAINT PK_sellers PRIMARY KEY (seller_id)
);

-- One row per product category (Portuguese to English).
CREATE TABLE dbo.category_translation (
    product_category_name         NVARCHAR(100) NOT NULL,
    product_category_name_english NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_category_translation PRIMARY KEY (product_category_name)
);
GO

-- Q: Tables created
SELECT s.name AS schema_name, t.name AS table_name
FROM sys.tables AS t
JOIN sys.schemas AS s ON s.schema_id = t.schema_id
WHERE s.name = N'dbo'
ORDER BY t.name;
GO
