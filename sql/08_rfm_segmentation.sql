/* =============================================================
   Script  : 08_rfm_segmentation.sql
   Purpose : Segment customers by Recency, Frequency and Monetary value
   Concepts: CTE chain, NTILE, CASE, DATEDIFF
   Scope   : delivered orders; revenue = item price (BRL), freight excluded.
   ============================================================= */
USE OlistEcommerce;
GO

/* Scoring rules
   R : NTILE(5) on days since last order (5 = most recent).
   F : fixed bands, NOT NTILE. Almost all customers have one order, and
       NTILE would split identical customers into different scores.
       1 order = 1, 2 orders = 3, 3 or more = 5.
   M : NTILE(5) on total revenue (5 = highest).
*/
CREATE OR ALTER VIEW dbo.vw_customer_rfm
AS
WITH base AS (
    SELECT customer_unique_id,
           DATEDIFF(DAY, MAX(order_date),
                    (SELECT DATEADD(DAY, 1, MAX(order_date)) FROM dbo.vw_delivered_orders)) AS recency_days,
           COUNT(*)     AS frequency,
           SUM(revenue) AS monetary
    FROM dbo.vw_delivered_orders
    GROUP BY customer_unique_id
),
scored AS (
    SELECT *,
           NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,
           CASE WHEN frequency >= 3 THEN 5 WHEN frequency = 2 THEN 3 ELSE 1 END AS f_score,
           NTILE(5) OVER (ORDER BY monetary, customer_unique_id) AS m_score
    FROM base
)
SELECT *,
       CASE
           WHEN f_score >= 3 AND r_score >= 4 THEN 'Champions'
           WHEN f_score >= 3                  THEN 'Loyal - cooling off'
           WHEN r_score >= 4 AND m_score >= 4 THEN 'Recent high value'
           WHEN r_score >= 4                  THEN 'Recent low value'
           WHEN r_score <= 2 AND m_score >= 4 THEN 'At risk high value'
           WHEN r_score <= 2                  THEN 'Hibernating'
           ELSE 'Needs attention'
       END AS segment
FROM scored;
GO

-- Q: R01 Segment summary
-- Business use: decide where a limited marketing budget should go.
SELECT segment,
       COUNT(*) AS customers,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS customer_share_pct,
       SUM(monetary) AS revenue,
       CAST(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER () AS DECIMAL(5,2)) AS revenue_share_pct,
       CAST(AVG(monetary) AS DECIMAL(10,2)) AS avg_spend,
       CAST(AVG(1.0 * recency_days) AS DECIMAL(8,0)) AS avg_recency_days
FROM dbo.vw_customer_rfm
GROUP BY segment
ORDER BY revenue DESC;
GO

-- Q: R02 Top 20 at-risk high value customers (action list for a win-back campaign)
SELECT TOP (20) customer_unique_id, recency_days, frequency, monetary
FROM dbo.vw_customer_rfm
WHERE segment = 'At risk high value'
ORDER BY monetary DESC, customer_unique_id;
GO
