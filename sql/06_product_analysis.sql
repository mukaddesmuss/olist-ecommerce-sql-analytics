/* =============================================================
   Script  : 06_product_analysis.sql
   Purpose : Which products and categories drive or hurt revenue?
   Concepts: multi-table JOIN, LEFT JOIN, RANK, PARTITION BY, Pareto, HAVING
   Scope   : delivered orders; revenue = item price (BRL), freight excluded.
   ============================================================= */
USE OlistEcommerce;
GO

-- Q: P01 Top 10 products by units sold (products have IDs, not names)
SELECT TOP (10)
       i.product_id,
       COALESCE(t.product_category_name_english, N'unknown') AS category,
       COUNT(*) AS units, SUM(i.price) AS revenue
FROM dbo.order_items AS i
JOIN dbo.orders AS o   ON o.order_id = i.order_id AND o.order_status = 'delivered'
JOIN dbo.products AS p ON p.product_id = i.product_id
LEFT JOIN dbo.category_translation AS t ON t.product_category_name = p.product_category_name
GROUP BY i.product_id, t.product_category_name_english
ORDER BY units DESC, revenue DESC, i.product_id;
GO

-- Q: P02 Top 10 products by revenue
SELECT TOP (10)
       i.product_id,
       COALESCE(t.product_category_name_english, N'unknown') AS category,
       COUNT(*) AS units, SUM(i.price) AS revenue,
       CAST(AVG(i.price) AS DECIMAL(10,2)) AS avg_price
FROM dbo.order_items AS i
JOIN dbo.orders AS o   ON o.order_id = i.order_id AND o.order_status = 'delivered'
JOIN dbo.products AS p ON p.product_id = i.product_id
LEFT JOIN dbo.category_translation AS t ON t.product_category_name = p.product_category_name
GROUP BY i.product_id, t.product_category_name_english
ORDER BY revenue DESC, i.product_id;
GO

-- Q: P03 Category performance
SELECT COALESCE(t.product_category_name_english, N'unknown') AS category,
       COUNT(*) AS units,
       SUM(i.price) AS revenue,
       CAST(100.0 * SUM(i.price) / SUM(SUM(i.price)) OVER () AS DECIMAL(5,2)) AS revenue_share_pct,
       RANK() OVER (ORDER BY SUM(i.price) DESC) AS revenue_rank
FROM dbo.order_items AS i
JOIN dbo.orders AS o   ON o.order_id = i.order_id AND o.order_status = 'delivered'
JOIN dbo.products AS p ON p.product_id = i.product_id
LEFT JOIN dbo.category_translation AS t ON t.product_category_name = p.product_category_name
GROUP BY t.product_category_name_english
ORDER BY revenue DESC;
GO

-- Q: P04 Revenue concentration: how many products make 80 percent of revenue?
WITH product_rev AS (
    SELECT i.product_id, SUM(i.price) AS revenue
    FROM dbo.order_items AS i
    JOIN dbo.orders AS o ON o.order_id = i.order_id AND o.order_status = 'delivered'
    GROUP BY i.product_id
),
running AS (
    SELECT revenue,
           SUM(revenue) OVER (ORDER BY revenue DESC, product_id
                              ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_revenue,
           SUM(revenue) OVER () AS total_revenue
    FROM product_rev
)
SELECT COUNT(*) AS products_sold,
       SUM(CASE WHEN running_revenue - revenue < 0.8 * total_revenue THEN 1 ELSE 0 END) AS products_for_80_pct,
       CAST(100.0 * SUM(CASE WHEN running_revenue - revenue < 0.8 * total_revenue THEN 1 ELSE 0 END)
            / COUNT(*) AS DECIMAL(5,1)) AS share_of_catalogue_pct
FROM running;
GO

-- Q: P05 Low performers: categories with weak reviews (at least 200 orders)
WITH order_category AS (
    SELECT DISTINCT i.order_id,
           COALESCE(t.product_category_name_english, N'unknown') AS category
    FROM dbo.order_items AS i
    JOIN dbo.products AS p ON p.product_id = i.product_id
    LEFT JOIN dbo.category_translation AS t ON t.product_category_name = p.product_category_name
)
SELECT TOP (10)
       c.category,
       COUNT(*) AS orders,
       CAST(AVG(1.0 * v.review_score) AS DECIMAL(4,2)) AS avg_review,
       CAST(100.0 * AVG(1.0 * v.is_late) AS DECIMAL(5,1)) AS late_pct
FROM order_category AS c
JOIN dbo.vw_delivered_orders AS v ON v.order_id = c.order_id
GROUP BY c.category
HAVING COUNT(*) >= 200
ORDER BY avg_review, c.category;
GO

-- Q: P06 Slow movers: products sold exactly once
WITH product_units AS (
    SELECT p.product_id, COUNT(o.order_id) AS units
    FROM dbo.products AS p
    LEFT JOIN dbo.order_items AS i ON i.product_id = p.product_id
    LEFT JOIN dbo.orders AS o ON o.order_id = i.order_id AND o.order_status = 'delivered'
    GROUP BY p.product_id
)
SELECT COUNT(*) AS catalogue_products,
       SUM(CASE WHEN units = 0 THEN 1 ELSE 0 END) AS never_delivered,
       SUM(CASE WHEN units = 1 THEN 1 ELSE 0 END) AS sold_once,
       SUM(CASE WHEN units >= 10 THEN 1 ELSE 0 END) AS sold_10_or_more
FROM product_units;
GO

-- Q: P07 Category trend: Jan-Aug 2018 vs Jan-Aug 2017, ten largest categories
SELECT TOP (10)
       COALESCE(t.product_category_name_english, N'unknown') AS category,
       SUM(CASE WHEN YEAR(o.order_purchase_timestamp) = 2017 THEN i.price ELSE 0 END) AS revenue_2017,
       SUM(CASE WHEN YEAR(o.order_purchase_timestamp) = 2018 THEN i.price ELSE 0 END) AS revenue_2018,
       CAST(100.0 * (SUM(CASE WHEN YEAR(o.order_purchase_timestamp) = 2018 THEN i.price ELSE 0 END)
                   - SUM(CASE WHEN YEAR(o.order_purchase_timestamp) = 2017 THEN i.price ELSE 0 END))
            / NULLIF(SUM(CASE WHEN YEAR(o.order_purchase_timestamp) = 2017 THEN i.price ELSE 0 END), 0)
            AS DECIMAL(10,1)) AS growth_pct
FROM dbo.order_items AS i
JOIN dbo.orders AS o   ON o.order_id = i.order_id AND o.order_status = 'delivered'
JOIN dbo.products AS p ON p.product_id = i.product_id
LEFT JOIN dbo.category_translation AS t ON t.product_category_name = p.product_category_name
WHERE MONTH(o.order_purchase_timestamp) <= 8
  AND YEAR(o.order_purchase_timestamp) IN (2017, 2018)
GROUP BY t.product_category_name_english
ORDER BY revenue_2018 DESC;
GO
