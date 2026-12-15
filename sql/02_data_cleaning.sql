/* =============================================================
   Script  : 02_data_cleaning.sql
   Purpose : Load CSV files into staging (all text), then clean and
             convert the data into the typed tables.
   Before  : Put the 8 Olist CSV files in C:\Users\Public\olist_data\
             (the script can be re-run safely).
   Concepts: staging pattern, BULK INSERT, TRY_CONVERT, NULLIF, TRIM,
             ROW_NUMBER de-duplication, transactions, foreign keys.
   ============================================================= */
USE OlistEcommerce;
GO

IF SCHEMA_ID(N'stg') IS NULL
    EXEC (N'CREATE SCHEMA stg');
GO

DROP TABLE IF EXISTS stg.customers;
CREATE TABLE stg.customers (
    customer_id                     NVARCHAR(400) NULL,
    customer_unique_id              NVARCHAR(400) NULL,
    customer_zip_code_prefix        NVARCHAR(400) NULL,
    customer_city                   NVARCHAR(400) NULL,
    customer_state                  NVARCHAR(400) NULL
);
BULK INSERT stg.customers
FROM 'C:\Users\Public\olist_data\olist_customers_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"',
      FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a',
      CODEPAGE = '65001', TABLOCK);
GO

DROP TABLE IF EXISTS stg.orders;
CREATE TABLE stg.orders (
    order_id                        NVARCHAR(400) NULL,
    customer_id                     NVARCHAR(400) NULL,
    order_status                    NVARCHAR(400) NULL,
    order_purchase_timestamp        NVARCHAR(400) NULL,
    order_approved_at               NVARCHAR(400) NULL,
    order_delivered_carrier_date    NVARCHAR(400) NULL,
    order_delivered_customer_date   NVARCHAR(400) NULL,
    order_estimated_delivery_date   NVARCHAR(400) NULL
);
BULK INSERT stg.orders
FROM 'C:\Users\Public\olist_data\olist_orders_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"',
      FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a',
      CODEPAGE = '65001', TABLOCK);
GO

DROP TABLE IF EXISTS stg.order_items;
CREATE TABLE stg.order_items (
    order_id                        NVARCHAR(400) NULL,
    order_item_id                   NVARCHAR(400) NULL,
    product_id                      NVARCHAR(400) NULL,
    seller_id                       NVARCHAR(400) NULL,
    shipping_limit_date             NVARCHAR(400) NULL,
    price                           NVARCHAR(400) NULL,
    freight_value                   NVARCHAR(400) NULL
);
BULK INSERT stg.order_items
FROM 'C:\Users\Public\olist_data\olist_order_items_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"',
      FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a',
      CODEPAGE = '65001', TABLOCK);
GO

DROP TABLE IF EXISTS stg.order_payments;
CREATE TABLE stg.order_payments (
    order_id                        NVARCHAR(400) NULL,
    payment_sequential              NVARCHAR(400) NULL,
    payment_type                    NVARCHAR(400) NULL,
    payment_installments            NVARCHAR(400) NULL,
    payment_value                   NVARCHAR(400) NULL
);
BULK INSERT stg.order_payments
FROM 'C:\Users\Public\olist_data\olist_order_payments_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"',
      FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a',
      CODEPAGE = '65001', TABLOCK);
GO

DROP TABLE IF EXISTS stg.order_reviews;
CREATE TABLE stg.order_reviews (
    review_id                       NVARCHAR(400) NULL,
    order_id                        NVARCHAR(400) NULL,
    review_score                    NVARCHAR(400) NULL,
    review_comment_title            NVARCHAR(400) NULL,
    review_comment_message          NVARCHAR(MAX) NULL,
    review_creation_date            NVARCHAR(400) NULL,
    review_answer_timestamp         NVARCHAR(400) NULL
);
BULK INSERT stg.order_reviews
FROM 'C:\Users\Public\olist_data\olist_order_reviews_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"',
      FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0d0a',
      CODEPAGE = '65001', TABLOCK);
GO

DROP TABLE IF EXISTS stg.products;
CREATE TABLE stg.products (
    product_id                      NVARCHAR(400) NULL,
    product_category_name           NVARCHAR(400) NULL,
    product_name_lenght             NVARCHAR(400) NULL,
    product_description_lenght      NVARCHAR(400) NULL,
    product_photos_qty              NVARCHAR(400) NULL,
    product_weight_g                NVARCHAR(400) NULL,
    product_length_cm               NVARCHAR(400) NULL,
    product_height_cm               NVARCHAR(400) NULL,
    product_width_cm                NVARCHAR(400) NULL
);
BULK INSERT stg.products
FROM 'C:\Users\Public\olist_data\olist_products_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"',
      FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a',
      CODEPAGE = '65001', TABLOCK);
GO

DROP TABLE IF EXISTS stg.sellers;
CREATE TABLE stg.sellers (
    seller_id                       NVARCHAR(400) NULL,
    seller_zip_code_prefix          NVARCHAR(400) NULL,
    seller_city                     NVARCHAR(400) NULL,
    seller_state                    NVARCHAR(400) NULL
);
BULK INSERT stg.sellers
FROM 'C:\Users\Public\olist_data\olist_sellers_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"',
      FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a',
      CODEPAGE = '65001', TABLOCK);
GO

DROP TABLE IF EXISTS stg.category_translation;
CREATE TABLE stg.category_translation (
    product_category_name           NVARCHAR(400) NULL,
    product_category_name_english   NVARCHAR(400) NULL
);
BULK INSERT stg.category_translation
FROM 'C:\Users\Public\olist_data\product_category_name_translation.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"',
      FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0d0a',
      CODEPAGE = '65001', TABLOCK);
GO

/* -------------------------------------------------------------
   Transform and load. NULLIF turns empty text into NULL.
   XACT_ABORT rolls the whole load back if any statement fails.
   ------------------------------------------------------------- */
/* Make the script re-runnable: drop foreign keys and indexes from a
   previous run, because they are re-created at the end. */
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(parent_object_id)) + N'.'
             + QUOTENAME(OBJECT_NAME(parent_object_id)) + N' DROP CONSTRAINT ' + QUOTENAME(name) + N';'
FROM sys.foreign_keys;
EXEC (@sql);
DROP INDEX IF EXISTS IX_orders_customer ON dbo.orders;
DROP INDEX IF EXISTS IX_orders_status_date ON dbo.orders;
DROP INDEX IF EXISTS IX_items_product ON dbo.order_items;
GO

SET XACT_ABORT ON;
BEGIN TRANSACTION;

DELETE FROM dbo.order_items;
DELETE FROM dbo.order_payments;
DELETE FROM dbo.order_reviews;
DELETE FROM dbo.orders;
DELETE FROM dbo.customers;
DELETE FROM dbo.products;
DELETE FROM dbo.sellers;
DELETE FROM dbo.category_translation;

INSERT INTO dbo.customers
SELECT customer_id,
       customer_unique_id,
       RIGHT('00000' + TRIM(customer_zip_code_prefix), 5),   -- keep leading zeros
       LOWER(TRIM(customer_city)),
       UPPER(TRIM(customer_state))
FROM stg.customers;

INSERT INTO dbo.orders
SELECT order_id,
       customer_id,
       LOWER(TRIM(order_status)),
       CONVERT(DATETIME2(0), order_purchase_timestamp, 120),
       TRY_CONVERT(DATETIME2(0), NULLIF(order_approved_at, ''), 120),
       TRY_CONVERT(DATETIME2(0), NULLIF(order_delivered_carrier_date, ''), 120),
       TRY_CONVERT(DATETIME2(0), NULLIF(order_delivered_customer_date, ''), 120),
       TRY_CONVERT(DATETIME2(0), NULLIF(order_estimated_delivery_date, ''), 120)
FROM stg.orders;

INSERT INTO dbo.order_items
SELECT order_id,
       CAST(order_item_id AS INT),
       product_id,
       seller_id,
       TRY_CONVERT(DATETIME2(0), shipping_limit_date, 120),
       CAST(price AS DECIMAL(10,2)),
       CAST(freight_value AS DECIMAL(10,2))
FROM stg.order_items;

INSERT INTO dbo.order_payments
SELECT order_id,
       CAST(payment_sequential AS INT),
       LOWER(TRIM(payment_type)),
       CAST(payment_installments AS INT),
       CAST(payment_value AS DECIMAL(10,2))
FROM stg.order_payments;

-- Remove exact key duplicates, keeping the latest answer.
WITH ranked AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY review_id, order_id
                              ORDER BY review_answer_timestamp DESC) AS rn
    FROM stg.order_reviews
)
INSERT INTO dbo.order_reviews
SELECT review_id,
       order_id,
       CAST(review_score AS TINYINT),
       NULLIF(TRIM(review_comment_title), N''),
       NULLIF(TRIM(review_comment_message), N''),
       TRY_CONVERT(DATETIME2(0), review_creation_date, 120),
       TRY_CONVERT(DATETIME2(0), review_answer_timestamp, 120)
FROM ranked
WHERE rn = 1;

-- A weight of 0 g is impossible, so it is stored as unknown.
INSERT INTO dbo.products
SELECT product_id,
       NULLIF(TRIM(product_category_name), N''),
       TRY_CAST(NULLIF(product_name_lenght, '') AS INT),
       TRY_CAST(NULLIF(product_description_lenght, '') AS INT),
       TRY_CAST(NULLIF(product_photos_qty, '') AS INT),
       NULLIF(TRY_CAST(NULLIF(product_weight_g, '') AS INT), 0),
       TRY_CAST(NULLIF(product_length_cm, '') AS INT),
       TRY_CAST(NULLIF(product_height_cm, '') AS INT),
       TRY_CAST(NULLIF(product_width_cm, '') AS INT)
FROM stg.products;

INSERT INTO dbo.sellers
SELECT seller_id,
       RIGHT('00000' + TRIM(seller_zip_code_prefix), 5),
       LOWER(TRIM(seller_city)),
       UPPER(TRIM(seller_state))
FROM stg.sellers;

INSERT INTO dbo.category_translation
SELECT TRIM(product_category_name), TRIM(product_category_name_english)
FROM stg.category_translation
WHERE NULLIF(TRIM(product_category_name), N'') IS NOT NULL;

-- Categories used by products but missing from the translation file.
INSERT INTO dbo.category_translation
SELECT DISTINCT p.product_category_name,
       CASE p.product_category_name
            WHEN N'pc_gamer' THEN N'pc_gamer'
            WHEN N'portateis_cozinha_e_preparadores_de_alimentos'
                 THEN N'portable_kitchen_food_preparers'
            ELSE p.product_category_name
       END
FROM dbo.products AS p
WHERE p.product_category_name IS NOT NULL
  AND NOT EXISTS (SELECT 1
                  FROM dbo.category_translation AS t
                  WHERE t.product_category_name = p.product_category_name);

COMMIT TRANSACTION;
GO

-- Foreign keys: these fail if any orphan row exists, which proves integrity.
ALTER TABLE dbo.orders ADD CONSTRAINT FK_orders_customers
    FOREIGN KEY (customer_id) REFERENCES dbo.customers (customer_id);
ALTER TABLE dbo.order_items ADD CONSTRAINT FK_items_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders (order_id);
ALTER TABLE dbo.order_items ADD CONSTRAINT FK_items_products
    FOREIGN KEY (product_id) REFERENCES dbo.products (product_id);
ALTER TABLE dbo.order_items ADD CONSTRAINT FK_items_sellers
    FOREIGN KEY (seller_id) REFERENCES dbo.sellers (seller_id);
ALTER TABLE dbo.order_payments ADD CONSTRAINT FK_payments_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders (order_id);
ALTER TABLE dbo.order_reviews ADD CONSTRAINT FK_reviews_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders (order_id);
ALTER TABLE dbo.products ADD CONSTRAINT FK_products_category
    FOREIGN KEY (product_category_name)
    REFERENCES dbo.category_translation (product_category_name);
GO

-- Indexes on the columns used most often in joins and filters.
CREATE INDEX IX_orders_customer ON dbo.orders (customer_id);
CREATE INDEX IX_orders_status_date ON dbo.orders (order_status, order_purchase_timestamp);
CREATE INDEX IX_items_product ON dbo.order_items (product_id) INCLUDE (price);
GO

/* -------------------------------------------------------------
   Analysis base view: ONE ROW PER DELIVERED ORDER.
   Items and reviews are aggregated BEFORE joining, so revenue
   is never multiplied by a one-to-many join.
   ------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_delivered_orders
AS
WITH items AS (
    SELECT order_id,
           COUNT(*)           AS item_count,
           SUM(price)         AS revenue,
           SUM(freight_value) AS freight
    FROM dbo.order_items
    GROUP BY order_id
),
reviews AS (
    SELECT order_id, review_score,
           ROW_NUMBER() OVER (PARTITION BY order_id
                              ORDER BY review_answer_timestamp DESC, review_id) AS rn
    FROM dbo.order_reviews
)
SELECT o.order_id,
       c.customer_unique_id,
       c.customer_state,
       c.customer_city,
       o.order_purchase_timestamp,
       CAST(o.order_purchase_timestamp AS DATE) AS order_date,
       DATEFROMPARTS(YEAR(o.order_purchase_timestamp),
                     MONTH(o.order_purchase_timestamp), 1) AS order_month,
       i.item_count,
       i.revenue,
       i.freight,
       DATEDIFF(DAY, o.order_purchase_timestamp,
                     o.order_delivered_customer_date) AS delivery_days,
       CASE
           WHEN o.order_delivered_customer_date IS NULL THEN NULL
           WHEN CAST(o.order_delivered_customer_date AS DATE)
                > CAST(o.order_estimated_delivery_date AS DATE) THEN 1
           ELSE 0
       END AS is_late,
       r.review_score
FROM dbo.orders AS o
JOIN dbo.customers AS c ON c.customer_id = o.customer_id
JOIN items AS i         ON i.order_id = o.order_id
LEFT JOIN reviews AS r  ON r.order_id = o.order_id AND r.rn = 1
WHERE o.order_status = 'delivered';
GO
