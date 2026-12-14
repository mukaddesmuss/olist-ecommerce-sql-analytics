/* =============================================================
   Script  : 09_advanced_sql_queries.sql
   Purpose : What affects satisfaction and retention, plus advanced patterns
   Concepts: conditional aggregation, ROW_NUMBER top-N per group, ROLLUP, gaps and islands, EXISTS
   Scope   : delivered orders; revenue = item price (BRL), freight excluded.
   ============================================================= */
USE OlistEcommerce;
GO

-- Q: A01 Delivery delay vs review score
-- Business use: is late delivery linked to unhappy customers?
SELECT CASE WHEN is_late = 1 THEN 'late' ELSE 'on time' END AS delivery,
       COUNT(*) AS orders,
       CAST(AVG(1.0 * review_score) AS DECIMAL(4,2)) AS avg_review,
       CAST(100.0 * SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END)
            / COUNT(review_score) AS DECIMAL(5,1)) AS bad_review_pct
FROM dbo.vw_delivered_orders
WHERE is_late IS NOT NULL
GROUP BY is_late
ORDER BY is_late;
GO

-- Q: A02 Delivery performance by state (at least 500 orders)
SELECT customer_state,
       COUNT(*) AS orders,
       CAST(AVG(1.0 * delivery_days) AS DECIMAL(5,1)) AS avg_delivery_days,
       CAST(100.0 * AVG(1.0 * is_late) AS DECIMAL(5,1)) AS late_pct,
       CAST(AVG(1.0 * review_score) AS DECIMAL(4,2)) AS avg_review
FROM dbo.vw_delivered_orders
GROUP BY customer_state
HAVING COUNT(*) >= 500
ORDER BY late_pct DESC;
GO

-- Q: A03 Does the first delivery experience relate to buying again?
-- Correlation only; this does not prove cause.
WITH first_order AS (
    SELECT customer_unique_id, is_late,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id
                              ORDER BY order_purchase_timestamp, order_id) AS rn,
           COUNT(*) OVER (PARTITION BY customer_unique_id) AS total_orders
    FROM dbo.vw_delivered_orders
)
SELECT CASE WHEN is_late = 1 THEN 'first order late' ELSE 'first order on time' END AS experience,
       COUNT(*) AS customers,
       CAST(100.0 * SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS repeat_rate_pct
FROM first_order
WHERE rn = 1 AND is_late IS NOT NULL
GROUP BY is_late
ORDER BY is_late;
GO

-- Q: A04 Top 3 categories in each of the five largest states
WITH top_states AS (
    SELECT TOP (5) customer_state
    FROM dbo.vw_delivered_orders
    GROUP BY customer_state
    ORDER BY SUM(revenue) DESC
),
state_category AS (
    SELECT v.customer_state,
           COALESCE(t.product_category_name_english, N'unknown') AS category,
           SUM(i.price) AS revenue
    FROM dbo.vw_delivered_orders AS v
    JOIN dbo.order_items AS i ON i.order_id = v.order_id
    JOIN dbo.products AS p    ON p.product_id = i.product_id
    LEFT JOIN dbo.category_translation AS t ON t.product_category_name = p.product_category_name
    WHERE EXISTS (SELECT 1 FROM top_states AS s WHERE s.customer_state = v.customer_state)
    GROUP BY v.customer_state, t.product_category_name_english
),
ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_state ORDER BY revenue DESC, category) AS rn
    FROM state_category
)
SELECT customer_state, rn AS category_rank, category, revenue
FROM ranked
WHERE rn <= 3
ORDER BY customer_state, rn;
GO

-- Q: A05 Revenue by year and quarter with subtotals (ROLLUP)
-- NULL in a column marks a subtotal row.
SELECT YEAR(order_date) AS order_year,
       DATEPART(QUARTER, order_date) AS order_quarter,
       SUM(revenue) AS revenue
FROM dbo.vw_delivered_orders
GROUP BY ROLLUP (YEAR(order_date), DATEPART(QUARTER, order_date))
ORDER BY order_year, order_quarter;
GO

-- Q: A06 Sellers: longest streaks of consecutive active months (gaps and islands)
WITH seller_month AS (
    SELECT DISTINCT i.seller_id,
           DATEDIFF(MONTH, '20160101', o.order_purchase_timestamp) AS month_no
    FROM dbo.order_items AS i
    JOIN dbo.orders AS o ON o.order_id = i.order_id
    WHERE o.order_status = 'delivered'
),
islands AS (
    SELECT seller_id,
           month_no - ROW_NUMBER() OVER (PARTITION BY seller_id ORDER BY month_no) AS island_id
    FROM seller_month
)
SELECT TOP (10) seller_id, COUNT(*) AS consecutive_months
FROM islands
GROUP BY seller_id, island_id
ORDER BY consecutive_months DESC, seller_id;
GO

-- Q: A07 Order value bands
WITH banded AS (
    SELECT revenue,
           CASE WHEN revenue < 50 THEN '1) under 50'
                WHEN revenue < 100 THEN '2) 50-99'
                WHEN revenue < 200 THEN '3) 100-199'
                WHEN revenue < 500 THEN '4) 200-499'
                ELSE '5) 500 and over' END AS value_band
    FROM dbo.vw_delivered_orders
)
SELECT value_band, COUNT(*) AS orders, SUM(revenue) AS revenue,
       CAST(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER () AS DECIMAL(5,1)) AS revenue_share_pct
FROM banded
GROUP BY value_band
ORDER BY value_band;
GO
