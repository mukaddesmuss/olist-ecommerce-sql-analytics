# E-Commerce Sales & Customer Analytics (SQL Server, T-SQL)

## Purpose and business scenario
I take the role of a data analyst at an online marketplace. Management asks:
how are sales developing, who are our customers, which products matter, and
why do so few customers return?

## Technologies
Microsoft SQL Server, T-SQL, SQL Server Management Studio (SSMS)

## Dataset
Brazilian E-Commerce Public Dataset by Olist (anonymised orders, 2016-2018).

- Kaggle: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce (CC BY-NC-SA 4.0)
- Files used here: https://github.com/olist/work-at-olist-data (commit `d9e4980`)

Data files are not stored in this repository.

## Database schema
```mermaid
erDiagram
    customers ||--o{ orders : places
    orders ||--o{ order_items : contains
    orders ||--o{ order_payments : "paid by"
    orders ||--o{ order_reviews : receives
    products ||--o{ order_items : "sold in"
    sellers ||--o{ order_items : ships
    category_translation |o--o{ products : names
```
`customer_id` is created per order; `customer_unique_id` identifies the person.

## Project structure
| Script | Content |
|---|---|
| `01_database_schema.sql` | Database, tables, primary keys |
| `02_data_cleaning.sql` | CSV import, cleaning, foreign keys, indexes, base view |
| `03_data_quality_checks.sql` | Reconciliation, duplicates, missing and inconsistent data |
| `04_sales_analysis.sql` | KPIs, growth, region, payments |
| `05_customer_analysis.sql` | Repeat rate, new vs returning, cohort retention |
| `06_product_analysis.sql` | Top products, categories, Pareto, low performers |
| `07_time_series_analysis.sql` | Daily, weekly, monthly, cumulative, year over year |
| `08_rfm_segmentation.sql` | RFM scoring and segments |
| `09_advanced_sql_queries.sql` | Delivery vs reviews, top-N per group, ROLLUP, gaps and islands |
| `10_views_and_stored_procedures.sql` | Reporting views and parameterised procedures |

## Metric definitions
- Sales = orders with status `delivered`.
- Revenue = sum of item price in BRL. Freight is reported separately.
- Trends use complete months only: January 2017 to August 2018.
- RFM frequency uses fixed bands (1, 2, 3+ orders) because most customers order once.

## Key query idea: avoid inflated revenue
Items and reviews are aggregated to one row per order **before** joining
(`vw_delivered_orders`), so a one-to-many join cannot multiply revenue.

## Findings
> These figures were calculated by running the analysis queries translated to
> DuckDB. On SQL Server I re-checked the order, customer and revenue totals,
> AOV and repeat rate (see the dashboard below); the remaining figures were
> not re-run on SQL Server and should be confirmed there.

**Sales**
- 96,478 delivered orders, 93,358 customers, R$ 13.22M revenue, average order R$ 137.04.
- January-August revenue grew 141.1% from 2017 to 2018, with orders up 139.9%. Growth came from more orders, not larger ones.
- Monthly revenue was roughly flat from January to August 2018 (about R$ 0.83M-0.98M).
- The best day was 24 November 2017 (Black Friday): 1,147 orders.
- Sao Paulo state gives 38.3% of revenue; the Southeast region gives 65.4%.

**Customers**
- Only 3.00% of customers bought more than once (5.51% of revenue).
- 29.6% of second orders were placed on the same day as the first.
- In every observable cohort, under 1% bought again in a given later month.
- "Recent high value" and "At risk high value" segments each give about 29% of revenue.

**Products**
- Top categories: health_beauty (9.3%), watches_gifts (8.8%), bed_bath_table (7.7%).
- 8,352 products (25.9% of those sold) make 80% of revenue.
- office_furniture has the weakest average review (3.64) among categories with 200+ orders.

**Delivery and satisfaction**
- Late orders average a 2.27 review score against 4.29 on time; 62.4% of late orders score 1-2.
- Repeat rate is 2.52% after a late first order and 3.04% after an on-time one.
- Among states with 500+ orders, Maranhao has the highest late rate (17.4%).

## Recommendations
1. Reduce late deliveries, starting with high-late-rate states and with Rio de Janeiro (large volume, 12.1% late).
2. Test a second-purchase offer in the first 90 days, and measure it against a control group.
3. Run a win-back campaign for the "At risk high value" segment (query R02 gives a sample list).
4. Review product quality and delivery for office_furniture.
5. Plan stock and delivery capacity ahead of Black Friday.

## Power BI dashboard
`powerbi/Olist_Dashboard.pbix` connects to the SQL Server views
(`vw_delivered_orders`, `vw_sales_items`, `vw_monthly_sales`, `vw_customer_rfm`).
It has three pages: sales, customers (RFM) and delivery. The headline cards
match the SQL results: revenue R$13.22M, AOV 137.04, repeat customers 3.00%.

| Sales | Customers | Delivery |
|---|---|---|
| ![Sales](powerbi/screenshots/01_sales.png) | ![Customers](powerbi/screenshots/02_customers.png) | ![Delivery](powerbi/screenshots/03_delivery.png) |

Open the file in Power BI Desktop and refresh the data (server `localhost\SQLEXPRESS`,
database `OlistEcommerce`).

## Limitations
Data ends in August 2018. There is no cost data, so profit cannot be measured.
Products have no names. Results are correlations, not proof of cause.

## How to run
1. Download https://github.com/olist/work-at-olist-data/archive/d9e49802f3e92d09ee94ab9ccc5e457f207a8959.zip
2. Copy the CSV files from its `datasets` folder to `C:\Users\Public\olist_data\`.
3. In SSMS, open the scripts in `sql/` one by one, in order 01 to 10, and press F5.

Requires SQL Server 2017 or later.
