/* =============================================================
   Script  : 04_sales_analysis.sql
   Purpose : How much do we sell, where, and how fast is it growing?
   Concepts: aggregates, CASE, GROUP BY, HAVING, LAG, window SUM
   Scope   : delivered orders; revenue = item price (BRL), freight excluded.
   ============================================================= */
USE OlistEcommerce;
GO

-- Q: S01 Headline KPIs
-- Business use: the top line of any sales report.
SELECT COUNT(*)                                   AS delivered_orders,
       COUNT(DISTINCT customer_unique_id)         AS customers,
       SUM(item_count)                            AS units_sold,
       SUM(revenue)                               AS revenue,
       SUM(freight)                               AS freight,
       CAST(SUM(revenue) / COUNT(*) AS DECIMAL(10,2)) AS avg_order_value
FROM dbo.vw_delivered_orders;
GO

-- Q: S02 Yearly sales
SELECT YEAR(order_date) AS order_year,
       COUNT(*)         AS orders,
       SUM(revenue)     AS revenue,
       CAST(SUM(revenue) / COUNT(*) AS DECIMAL(10,2)) AS avg_order_value,
       MIN(order_date)  AS first_day,
       MAX(order_date)  AS last_day
FROM dbo.vw_delivered_orders
GROUP BY YEAR(order_date)
ORDER BY order_year;
GO

-- Q: S03 Like-for-like growth (January to August, 2018 vs 2017)
-- Business use: years are only comparable over the same months.
WITH y AS (
    SELECT SUM(CASE WHEN YEAR(order_date) = 2017 THEN revenue ELSE 0 END) AS revenue_2017,
           SUM(CASE WHEN YEAR(order_date) = 2018 THEN revenue ELSE 0 END) AS revenue_2018,
           SUM(CASE WHEN YEAR(order_date) = 2017 THEN 1 ELSE 0 END)       AS orders_2017,
           SUM(CASE WHEN YEAR(order_date) = 2018 THEN 1 ELSE 0 END)       AS orders_2018
    FROM dbo.vw_delivered_orders
    WHERE MONTH(order_date) <= 8 AND YEAR(order_date) IN (2017, 2018)
)
SELECT revenue_2017, revenue_2018,
       CAST(100.0 * (revenue_2018 - revenue_2017) / revenue_2017 AS DECIMAL(10,1)) AS revenue_growth_pct,
       orders_2017, orders_2018,
       CAST(100.0 * (orders_2018 - orders_2017) / orders_2017 AS DECIMAL(10,1))    AS order_growth_pct
FROM y;
GO

-- Q: S04 Monthly revenue and month over month growth
-- Only complete months (Jan 2017 to Aug 2018).
WITH monthly AS (
    SELECT order_month, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM dbo.vw_delivered_orders
    WHERE order_date >= '20170101' AND order_date < '20180901'
    GROUP BY order_month
)
SELECT order_month, orders, revenue,
       CAST(100.0 * (revenue - LAG(revenue) OVER (ORDER BY order_month))
            / NULLIF(LAG(revenue) OVER (ORDER BY order_month), 0) AS DECIMAL(10,1)) AS mom_growth_pct
FROM monthly
ORDER BY order_month;
GO

-- Q: S05 Sales by state
SELECT customer_state,
       COUNT(*)     AS orders,
       SUM(revenue) AS revenue,
       CAST(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER () AS DECIMAL(5,2)) AS revenue_share_pct,
       CAST(SUM(revenue) / COUNT(*) AS DECIMAL(10,2))                         AS avg_order_value,
       CAST(100.0 * SUM(freight) / SUM(revenue) AS DECIMAL(5,1))              AS freight_to_revenue_pct
FROM dbo.vw_delivered_orders
GROUP BY customer_state
ORDER BY revenue DESC;
GO

-- Q: S06 Sales by Brazilian macro-region (all sales are within Brazil)
WITH mapped AS (
    SELECT revenue,
           CASE
               WHEN customer_state IN ('SP','RJ','MG','ES') THEN 'Southeast'
               WHEN customer_state IN ('PR','SC','RS') THEN 'South'
               WHEN customer_state IN ('DF','GO','MT','MS') THEN 'Center-West'
               WHEN customer_state IN ('BA','SE','AL','PE','PB','RN','CE','PI','MA') THEN 'Northeast'
               ELSE 'North'
           END AS region
    FROM dbo.vw_delivered_orders
)
SELECT region, COUNT(*) AS orders, SUM(revenue) AS revenue,
       CAST(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER () AS DECIMAL(5,2)) AS revenue_share_pct
FROM mapped
GROUP BY region
ORDER BY revenue DESC;
GO

-- Q: S07 Cities with at least 1000 orders (HAVING filters groups)
SELECT customer_city, customer_state, COUNT(*) AS orders, SUM(revenue) AS revenue
FROM dbo.vw_delivered_orders
GROUP BY customer_city, customer_state
HAVING COUNT(*) >= 1000
ORDER BY revenue DESC;
GO

-- Q: S08 Payment methods
SELECT p.payment_type,
       COUNT(DISTINCT p.order_id) AS orders,
       SUM(p.payment_value)       AS paid_value,
       CAST(AVG(1.0 * p.payment_installments) AS DECIMAL(5,2)) AS avg_installments
FROM dbo.order_payments AS p
JOIN dbo.orders AS o ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.payment_type
ORDER BY paid_value DESC;
GO
