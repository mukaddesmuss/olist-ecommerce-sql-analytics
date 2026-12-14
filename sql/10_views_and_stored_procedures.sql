/* =============================================================
   Script  : 10_views_and_stored_procedures.sql
   Purpose : Reusable objects for reports and Power BI.
   Concepts: CREATE OR ALTER VIEW / PROCEDURE, parameters, defaults,
             input validation, SET NOCOUNT ON.
   ============================================================= */
USE OlistEcommerce;
GO

CREATE OR ALTER VIEW dbo.vw_monthly_sales
AS
SELECT order_month,
       COUNT(*) AS orders,
       COUNT(DISTINCT customer_unique_id) AS customers,
       SUM(revenue) AS revenue,
       CAST(SUM(revenue) / COUNT(*) AS DECIMAL(10,2)) AS avg_order_value
FROM dbo.vw_delivered_orders
GROUP BY order_month;
GO

-- One row per delivered item line: the fact table for Power BI.
CREATE OR ALTER VIEW dbo.vw_sales_items
AS
SELECT i.order_id, i.order_item_id, v.order_date, v.customer_unique_id, v.customer_state,
       i.product_id, i.seller_id,
       COALESCE(t.product_category_name_english, N'unknown') AS category,
       i.price, i.freight_value
FROM dbo.order_items AS i
JOIN dbo.vw_delivered_orders AS v ON v.order_id = i.order_id
JOIN dbo.products AS p ON p.product_id = i.product_id
LEFT JOIN dbo.category_translation AS t ON t.product_category_name = p.product_category_name;
GO

CREATE OR ALTER PROCEDURE dbo.usp_sales_summary
    @start_date DATE,
    @end_date   DATE            -- inclusive
AS
BEGIN
    SET NOCOUNT ON;

    IF @start_date IS NULL OR @end_date IS NULL OR @start_date > @end_date
        THROW 50001, 'Provide a valid date range (start_date <= end_date).', 1;

    SELECT @start_date AS start_date, @end_date AS end_date,
           COUNT(*) AS orders,
           COUNT(DISTINCT customer_unique_id) AS customers,
           SUM(revenue) AS revenue,
           CAST(SUM(revenue) / NULLIF(COUNT(*), 0) AS DECIMAL(10,2)) AS avg_order_value
    FROM dbo.vw_delivered_orders
    WHERE order_date >= @start_date AND order_date <= @end_date;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_top_products
    @top_n    INT = 10,
    @category NVARCHAR(100) = NULL   -- English name; NULL = all categories
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@top_n) product_id, category, COUNT(*) AS units, SUM(price) AS revenue
    FROM dbo.vw_sales_items
    WHERE @category IS NULL OR category = @category
    GROUP BY product_id, category
    ORDER BY revenue DESC, product_id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_customer_profile
    @customer_unique_id CHAR(32)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT customer_unique_id, recency_days, frequency, monetary, segment
    FROM dbo.vw_customer_rfm
    WHERE customer_unique_id = @customer_unique_id;

    SELECT order_id, order_date, revenue, review_score
    FROM dbo.vw_delivered_orders
    WHERE customer_unique_id = @customer_unique_id
    ORDER BY order_date;
END;
GO

-- Q: V01 Test: sales summary for the first half of 2018
EXEC dbo.usp_sales_summary @start_date = '20180101', @end_date = '20180630';
GO

-- Q: V02 Test: top 5 health and beauty products
EXEC dbo.usp_top_products @top_n = 5, @category = N'health_beauty';
GO

-- Q: V03 Test: profile of the highest spending customer
DECLARE @id CHAR(32) =
    (SELECT TOP (1) customer_unique_id FROM dbo.vw_customer_rfm
     ORDER BY monetary DESC, customer_unique_id);
EXEC dbo.usp_customer_profile @customer_unique_id = @id;
GO

-- Q: V04 Test: monthly sales view
SELECT TOP (12) * FROM dbo.vw_monthly_sales ORDER BY order_month DESC;
GO
