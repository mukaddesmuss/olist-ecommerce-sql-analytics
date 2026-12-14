/* =============================================================
   Script  : 05_customer_analysis.sql
   Purpose : Who buys, who is valuable, and who comes back?
   Concepts: CTE, ROW_NUMBER, DENSE_RANK, LEAD, subquery, cohort analysis
   Scope   : delivered orders; revenue = item price (BRL), freight excluded.
   ============================================================= */
USE OlistEcommerce;
GO

-- Q: C01 Repeat purchase rate
-- customer_unique_id is the person; customer_id changes on every order.
WITH per_customer AS (
    SELECT customer_unique_id, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM dbo.vw_delivered_orders
    GROUP BY customer_unique_id
)
SELECT COUNT(*) AS customers,
       SUM(CASE WHEN orders > 1 THEN 1 ELSE 0 END) AS repeat_customers,
       CAST(100.0 * SUM(CASE WHEN orders > 1 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS repeat_rate_pct,
       CAST(100.0 * SUM(CASE WHEN orders > 1 THEN revenue ELSE 0 END) / SUM(revenue) AS DECIMAL(5,2)) AS repeat_revenue_share_pct
FROM per_customer;
GO

-- Q: C02 Top 10 customers by revenue
SELECT TOP (10)
       customer_unique_id, COUNT(*) AS orders, SUM(revenue) AS revenue,
       DENSE_RANK() OVER (ORDER BY SUM(revenue) DESC) AS revenue_rank
FROM dbo.vw_delivered_orders
GROUP BY customer_unique_id
ORDER BY revenue DESC, customer_unique_id;
GO

-- Q: C03 Top 10 customers by number of orders
SELECT TOP (10)
       customer_unique_id, COUNT(*) AS orders, SUM(revenue) AS revenue
FROM dbo.vw_delivered_orders
GROUP BY customer_unique_id
ORDER BY orders DESC, revenue DESC, customer_unique_id;
GO

-- Q: C04 Customers above the average customer spend (subquery)
WITH per_customer AS (
    SELECT customer_unique_id, SUM(revenue) AS revenue
    FROM dbo.vw_delivered_orders
    GROUP BY customer_unique_id
)
SELECT COUNT(*) AS above_average_customers,
       SUM(revenue) AS their_revenue,
       (SELECT CAST(AVG(revenue) AS DECIMAL(10,2)) FROM per_customer) AS average_spend
FROM per_customer
WHERE revenue > (SELECT AVG(revenue) FROM per_customer);
GO

-- Q: C05 New vs returning customers by month
WITH sequenced AS (
    SELECT order_month, revenue,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id
                              ORDER BY order_purchase_timestamp, order_id) AS order_no
    FROM dbo.vw_delivered_orders
)
SELECT order_month,
       SUM(CASE WHEN order_no = 1 THEN 1 ELSE 0 END)       AS new_customer_orders,
       SUM(CASE WHEN order_no > 1 THEN 1 ELSE 0 END)       AS returning_orders,
       SUM(CASE WHEN order_no = 1 THEN revenue ELSE 0 END) AS new_revenue,
       SUM(CASE WHEN order_no > 1 THEN revenue ELSE 0 END) AS returning_revenue
FROM sequenced
WHERE order_month >= '20170101' AND order_month <= '20180801'
GROUP BY order_month
ORDER BY order_month;
GO

-- Q: C06 Days between first and second order (LEAD)
-- Same-day orders are counted separately: they are often one shopping visit.
WITH sequenced AS (
    SELECT order_date,
           LEAD(order_date) OVER (PARTITION BY customer_unique_id
                                  ORDER BY order_purchase_timestamp, order_id) AS next_date,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id
                              ORDER BY order_purchase_timestamp, order_id) AS order_no
    FROM dbo.vw_delivered_orders
),
gaps AS (
    SELECT DATEDIFF(DAY, order_date, next_date) AS gap_days
    FROM sequenced
    WHERE order_no = 1 AND next_date IS NOT NULL
)
SELECT CASE
           WHEN gap_days = 0   THEN '1) same day'
           WHEN gap_days <= 30 THEN '2) 1-30 days'
           WHEN gap_days <= 90 THEN '3) 31-90 days'
           WHEN gap_days <= 180 THEN '4) 91-180 days'
           ELSE '5) over 180 days'
       END AS gap_band,
       COUNT(*) AS customers,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS share_pct
FROM gaps
GROUP BY CASE
           WHEN gap_days = 0   THEN '1) same day'
           WHEN gap_days <= 30 THEN '2) 1-30 days'
           WHEN gap_days <= 90 THEN '3) 31-90 days'
           WHEN gap_days <= 180 THEN '4) 91-180 days'
           ELSE '5) over 180 days'
       END
ORDER BY gap_band;
GO

-- Q: C07 Monthly cohort retention (share of cohort buying again, months 1 to 6)
-- NULL means that month is not yet observable in the data.
WITH first_order AS (
    SELECT customer_unique_id, MIN(order_month) AS cohort_month
    FROM dbo.vw_delivered_orders
    GROUP BY customer_unique_id
),
activity AS (
    SELECT DISTINCT f.cohort_month, o.customer_unique_id,
           DATEDIFF(MONTH, f.cohort_month, o.order_month) AS month_no
    FROM dbo.vw_delivered_orders AS o
    JOIN first_order AS f ON f.customer_unique_id = o.customer_unique_id
),
cohort AS (
    SELECT cohort_month,
           SUM(CASE WHEN month_no = 0 THEN 1 ELSE 0 END) AS cohort_size,
           SUM(CASE WHEN month_no = 1 THEN 1 ELSE 0 END) AS m1,
           SUM(CASE WHEN month_no = 2 THEN 1 ELSE 0 END) AS m2,
           SUM(CASE WHEN month_no = 3 THEN 1 ELSE 0 END) AS m3,
           SUM(CASE WHEN month_no = 6 THEN 1 ELSE 0 END) AS m6
    FROM activity
    GROUP BY cohort_month
)
SELECT cohort_month, cohort_size,
       CASE WHEN DATEADD(MONTH, 1, cohort_month) <= '20180801' THEN CAST(100.0 * m1 / cohort_size AS DECIMAL(5,2)) END AS month_1_pct,
       CASE WHEN DATEADD(MONTH, 2, cohort_month) <= '20180801' THEN CAST(100.0 * m2 / cohort_size AS DECIMAL(5,2)) END AS month_2_pct,
       CASE WHEN DATEADD(MONTH, 3, cohort_month) <= '20180801' THEN CAST(100.0 * m3 / cohort_size AS DECIMAL(5,2)) END AS month_3_pct,
       CASE WHEN DATEADD(MONTH, 6, cohort_month) <= '20180801' THEN CAST(100.0 * m6 / cohort_size AS DECIMAL(5,2)) END AS month_6_pct
FROM cohort
WHERE cohort_month >= '20170101' AND cohort_month <= '20180801'
ORDER BY cohort_month;
GO
