/* =============================================================
   Script  : 03_data_quality_checks.sql
   Purpose : Verify row counts, duplicates, missing values and
             inconsistent records before analysing anything.
   Concepts: UNION ALL, COUNT(DISTINCT), HAVING, CASE, NOT EXISTS.
   ============================================================= */
USE OlistEcommerce;
GO

-- Q: Q01 Row count reconciliation (staging vs clean)
SELECT 'customers' AS table_name, (SELECT COUNT(*) FROM stg.customers) AS staged, COUNT(*) AS loaded FROM dbo.customers
UNION ALL SELECT 'orders',         (SELECT COUNT(*) FROM stg.orders),         COUNT(*) FROM dbo.orders
UNION ALL SELECT 'order_items',    (SELECT COUNT(*) FROM stg.order_items),    COUNT(*) FROM dbo.order_items
UNION ALL SELECT 'order_payments', (SELECT COUNT(*) FROM stg.order_payments), COUNT(*) FROM dbo.order_payments
UNION ALL SELECT 'order_reviews',  (SELECT COUNT(*) FROM stg.order_reviews),  COUNT(*) FROM dbo.order_reviews
UNION ALL SELECT 'products',       (SELECT COUNT(*) FROM stg.products),       COUNT(*) FROM dbo.products
UNION ALL SELECT 'sellers',        (SELECT COUNT(*) FROM stg.sellers),        COUNT(*) FROM dbo.sellers;
GO

-- Q: Q02 Duplicate checks
SELECT 'review_id used on more than one order' AS check_name, COUNT(*) AS issue_count
FROM (SELECT review_id FROM dbo.order_reviews GROUP BY review_id HAVING COUNT(*) > 1) AS d
UNION ALL
SELECT 'orders with more than one review', COUNT(*)
FROM (SELECT order_id FROM dbo.order_reviews GROUP BY order_id HAVING COUNT(*) > 1) AS d
UNION ALL
SELECT 'customer records beyond unique persons', COUNT(*) - COUNT(DISTINCT customer_unique_id)
FROM dbo.customers;
GO

-- Q: Q03 Missing values
SELECT 'orders: delivered but no delivery date' AS check_name, COUNT(*) AS issue_count
FROM dbo.orders WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL
UNION ALL SELECT 'orders: no approval date', COUNT(*) FROM dbo.orders WHERE order_approved_at IS NULL
UNION ALL SELECT 'orders: no items', COUNT(*) FROM dbo.orders AS o
    WHERE NOT EXISTS (SELECT 1 FROM dbo.order_items AS i WHERE i.order_id = o.order_id)
UNION ALL SELECT 'orders: no payment', COUNT(*) FROM dbo.orders AS o
    WHERE NOT EXISTS (SELECT 1 FROM dbo.order_payments AS p WHERE p.order_id = o.order_id)
UNION ALL SELECT 'products: no category', COUNT(*) FROM dbo.products WHERE product_category_name IS NULL
UNION ALL SELECT 'products: no weight', COUNT(*) FROM dbo.products WHERE product_weight_g IS NULL;
GO

-- Q: Q04 Inconsistent records
SELECT 'delivered to customer before carrier pickup' AS check_name, COUNT(*) AS issue_count
FROM dbo.orders WHERE order_delivered_customer_date < order_delivered_carrier_date
UNION ALL SELECT 'payment with zero value', COUNT(*) FROM dbo.order_payments WHERE payment_value = 0
UNION ALL SELECT 'payment type not_defined', COUNT(*) FROM dbo.order_payments WHERE payment_type = 'not_defined'
UNION ALL SELECT 'card payment with 0 installments', COUNT(*) FROM dbo.order_payments
    WHERE payment_type = 'credit_card' AND payment_installments = 0
UNION ALL SELECT 'item price not positive', COUNT(*) FROM dbo.order_items WHERE price <= 0;
GO

-- Q: Q05 Payments that do not match items plus freight (over 1 BRL)
WITH i AS (SELECT order_id, SUM(price + freight_value) AS item_total
           FROM dbo.order_items GROUP BY order_id),
     p AS (SELECT order_id, SUM(payment_value) AS paid_total
           FROM dbo.order_payments GROUP BY order_id)
SELECT COUNT(*) AS compared_orders,
       SUM(CASE WHEN ABS(p.paid_total - i.item_total) > 1 THEN 1 ELSE 0 END) AS mismatched_orders
FROM i
JOIN p ON p.order_id = i.order_id;
GO

-- Q: Q06 Order status distribution
SELECT order_status,
       COUNT(*) AS order_count,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS share_pct
FROM dbo.orders
GROUP BY order_status
ORDER BY order_count DESC;
GO

-- Q: Q07 Monthly coverage (find incomplete months)
SELECT DATEFROMPARTS(YEAR(order_purchase_timestamp), MONTH(order_purchase_timestamp), 1) AS order_month,
       COUNT(*) AS order_count,
       COUNT(DISTINCT CAST(order_purchase_timestamp AS DATE)) AS days_with_orders
FROM dbo.orders
GROUP BY DATEFROMPARTS(YEAR(order_purchase_timestamp), MONTH(order_purchase_timestamp), 1)
ORDER BY order_month;
GO
