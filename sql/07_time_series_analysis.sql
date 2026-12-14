/* =============================================================
   Script  : 07_time_series_analysis.sql
   Purpose : Daily, weekly and monthly patterns, running totals, best periods
   Concepts: date functions, temporary table, moving average, cumulative SUM, LAG
   Scope   : delivered orders; revenue = item price (BRL), freight excluded.
   ============================================================= */
USE OlistEcommerce;
GO

-- A temporary table holds daily totals so later queries can reuse them.
DROP TABLE IF EXISTS #daily;

SELECT order_date, COUNT(*) AS orders, SUM(revenue) AS revenue
INTO #daily
FROM dbo.vw_delivered_orders
WHERE order_date >= '20170101' AND order_date < '20180901'
GROUP BY order_date;
GO

-- Q: T01 Best 10 days
SELECT TOP (10) order_date, orders, revenue
FROM #daily
ORDER BY revenue DESC;
GO

-- Q: T02 Last 30 days with 7-day moving average
WITH m AS (
    SELECT order_date, revenue,
           CAST(AVG(revenue) OVER (ORDER BY order_date
                                   ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS DECIMAL(12,2)) AS moving_avg_7d
    FROM #daily
)
SELECT TOP (30) order_date, revenue, moving_avg_7d
FROM m
ORDER BY order_date DESC;
GO

-- Q: T03 Weekly sales (weeks start on Monday, independent of server settings)
WITH w AS (
    SELECT DATEADD(DAY, -(DATEDIFF(DAY, '19000101', order_date) % 7), order_date) AS week_start,
           orders, revenue
    FROM #daily
)
SELECT TOP (10) week_start, SUM(orders) AS orders, SUM(revenue) AS revenue
FROM w
GROUP BY week_start
ORDER BY revenue DESC;
GO

-- Q: T04 Day of week pattern (1 = Monday)
SELECT DATEDIFF(DAY, '19000101', order_date) % 7 + 1 AS weekday_no,
       SUM(orders) AS orders,
       CAST(AVG(1.0 * orders) AS DECIMAL(8,1)) AS avg_orders_per_day
FROM #daily
GROUP BY DATEDIFF(DAY, '19000101', order_date) % 7 + 1
ORDER BY weekday_no;
GO

-- Q: T05 Hour of day pattern
SELECT DATEPART(HOUR, order_purchase_timestamp) AS order_hour, COUNT(*) AS orders
FROM dbo.vw_delivered_orders
GROUP BY DATEPART(HOUR, order_purchase_timestamp)
ORDER BY order_hour;
GO

-- Q: T06 Cumulative revenue within each year
WITH monthly AS (
    SELECT DATEFROMPARTS(YEAR(order_date), MONTH(order_date), 1) AS order_month,
           SUM(revenue) AS revenue
    FROM #daily
    GROUP BY DATEFROMPARTS(YEAR(order_date), MONTH(order_date), 1)
)
SELECT order_month, revenue,
       SUM(revenue) OVER (PARTITION BY YEAR(order_month)
                          ORDER BY order_month) AS cumulative_revenue
FROM monthly
ORDER BY order_month;
GO

-- Q: T07 Same month last year (LAG over 12 rows)
WITH monthly AS (
    SELECT DATEFROMPARTS(YEAR(order_date), MONTH(order_date), 1) AS order_month,
           SUM(revenue) AS revenue
    FROM #daily
    GROUP BY DATEFROMPARTS(YEAR(order_date), MONTH(order_date), 1)
),
compared AS (
    SELECT order_month, revenue,
           LAG(revenue, 12) OVER (ORDER BY order_month) AS revenue_last_year
    FROM monthly
)
SELECT order_month, revenue, revenue_last_year,
       CAST(100.0 * (revenue - revenue_last_year) / revenue_last_year AS DECIMAL(10,1)) AS yoy_growth_pct
FROM compared
WHERE revenue_last_year IS NOT NULL
ORDER BY order_month;
GO

DROP TABLE IF EXISTS #daily;
GO
