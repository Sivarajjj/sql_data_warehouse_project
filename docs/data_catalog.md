# Gold layer data catalog

The PostgreSQL `gold` schema combines CRM sales and product data with ERP customer, location and category data. Its three views form a star schema for sales reporting.

| View | What one row represents | Expected rows in the sample dataset |
| --- | --- | ---: |
| [`gold.dim_customers`](#golddim_customers) | One customer | 18,484 |
| [`gold.dim_products`](#golddim_products) | One current product | 295 |
| [`gold.fact_sales`](#goldfact_sales) | One sales order line | 60,398 |

## Star schema

```mermaid
erDiagram
    DIM_CUSTOMERS ||--o{ FACT_SALES : places
    DIM_PRODUCTS ||--o{ FACT_SALES : appears_in
    DIM_CUSTOMERS {
        bigint customer_key PK
        integer customer_id
        varchar customer_number
        varchar first_name
        varchar last_name
        varchar country
        varchar marital_status
        varchar gender
        date birth_date
        date create_date
    }
    FACT_SALES {
        varchar order_number
        bigint product_key FK
        bigint customer_key FK
        date order_date
        date shipping_date
        date due_date
        numeric sales_amount
        integer quantity
        numeric unit_price
    }
    DIM_PRODUCTS {
        bigint product_key PK
        integer product_id
        varchar product_number
        varchar product_name
        varchar category_id
        varchar category
        varchar subcategory
        varchar maintenance
        numeric product_cost
        varchar product_line
        date start_date
        date end_date
    }
```

The diagram shows the intended relationships. PostgreSQL does not enforce primary or foreign keys on these views. A missing dimension match leaves a null key in the sales view. Multiple matches can duplicate a sales line.

**Data types** follow the project’s Silver DDL. The views inherit the types of directly selected columns. If the existing Silver tables use `integer` for monetary amounts, those Gold columns also use `integer`. See [Verify the deployed schema](#verify-the-deployed-schema) for the exact types.

## gold.dim_customers

Combines customer identity, location and demographic information. Both ERP tables join to the CRM customer number using left joins, so customers remain visible when ERP details are missing.

| Column | Type | Source or calculation | Meaning |
| --- | --- | --- | --- |
| `customer_key` | bigint | `ROW_NUMBER()` ordered by `cst_id` | Surrogate key used to join sales to customers. |
| `customer_id` | integer | `cc.cst_id` | CRM identifier used to look up the customer on a sales line. |
| `customer_number` | varchar | `cc.cst_key` | Business key matched to `ec.cid` and `el.cid`. |
| `first_name` | varchar | `cc.cst_firstname` | Customer’s first name. |
| `last_name` | varchar | `cc.cst_lastname` | Customer’s last name. |
| `country` | varchar | `el.cntry` | Standardized country from ERP. |
| `marital_status` | varchar | `cc.cst_marital_status` | `MARRIED`, `SINGLE` or `N/A`. |
| `gender` | varchar | `cc.cst_gndr`, then `ec.gen` | Uses CRM when available. If CRM is null or `N/A`, uses ERP and defaults to `N/A` if ERP is null. |
| `birth_date` | date | `ec.bdate` | Date of birth. Silver converts future dates to null. |
| `create_date` | date | `cc.cst_create_date` | Date the CRM customer record was created. |

**Sources**  
`cc` = `silver.crm_cust_info` · `ec` = `silver.erp_cust_az12` · `el` = `silver.erp_loc_a101`

Customer names and birth dates are personal information. Restrict access to reports that expose individual records.

## gold.dim_products

Includes only product versions where `cp.prd_end_dt IS NULL`. A left join on `cp.cat_id = ep.id` keeps products even when the ERP category is missing.

| Column | Type | Source or calculation | Meaning |
| --- | --- | --- | --- |
| `product_key` | bigint | `ROW_NUMBER()` ordered by `prd_start_dt, prd_key` | Surrogate key used to join sales to products. |
| `product_id` | integer | `cp.prd_id` | CRM identifier for the current product record. |
| `product_number` | varchar | `cp.prd_key` | Business key matched to the product on a sales line. |
| `product_name` | varchar | `cp.prd_nm` | Product name. |
| `category_id` | varchar | `cp.cat_id` | Category code extracted from the original CRM product key. |
| `category` | varchar | `ep.cat` | Main product category, such as Accessories. |
| `subcategory` | varchar | `ep.subcat` | Product group within a category, such as Helmets. |
| `maintenance` | varchar | `ep.maintenance` | ERP maintenance indicator for the category record. |
| `product_cost` | numeric(18,2) | `cp.prd_cost` | Current product cost. Silver maps missing costs to zero. |
| `product_line` | varchar | `cp.prd_line` | `MOUNTAIN`, `ROAD`, `OTHER SALES`, `TOURING` or `N/A`. |
| `start_date` | date | `cp.prd_start_dt` | First effective date of the current version. |
| `end_date` | date | `cp.prd_end_dt` | Always null because the view selects current versions only. |

**Sources**  
`cp` = `silver.crm_prd_info` · `ep` = `silver.erp_px_cat_g1v2`

**Historical reporting limitation** — Older sales use current product attributes. Historical profit calculations require the cost effective on the sale date. The current product cost alone cannot establish historical profit.

## gold.fact_sales

Starts with `silver.crm_sales_details` and uses left joins to find the product and customer surrogate keys. An order can include several products, so the same order number can appear on multiple rows.

| Column | Type | Source or calculation | Meaning |
| --- | --- | --- | --- |
| `order_number` | varchar | `cs.sls_ord_num` | Order identifier shared by all lines in an order. |
| `product_key` | bigint | `p.product_key` | Product found via `cs.sls_prd_key = p.product_number`. |
| `customer_key` | bigint | `c.customer_key` | Customer found via `cs.sls_cust_id = c.customer_id`. |
| `order_date` | date | `cs.sls_order_dt` | Date the order was placed. Invalid source dates become null. |
| `shipping_date` | date | `cs.sls_ship_dt` | Date the order shipped. |
| `due_date` | date | `cs.sls_due_dt` | Expected completion date for the order. |
| `sales_amount` | numeric(18,2) | `cs.sls_sales` | Total sales value for the line. |
| `quantity` | integer | `cs.sls_quantity` | Units sold on the line. |
| `unit_price` | numeric(18,2) | `cs.sls_price` | Selling price per unit. |

**Sources**  
`cs` = `silver.crm_sales_details` · `p` = `gold.dim_products` · `c` = `gold.dim_customers`

The project assumes positive sales without discounts or returns. Under that rule, `sales_amount = quantity * unit_price`. A shipment after its due date can indicate a late shipment. An order date after its shipping date needs investigation.

## Sales metrics

Use `COUNT(DISTINCT order_number)` for orders. Using `COUNT(*)` counts individual order lines. The weighted average price divides total sales by total units.

```sql
SELECT
    SUM(sales_amount) AS total_sales,
    SUM(quantity) AS units_sold,
    COUNT(DISTINCT order_number) AS total_orders,
    COUNT(DISTINCT customer_key) AS purchasing_customers,
    COUNT(DISTINCT product_key) AS distinct_products_sold,
    ROUND(SUM(sales_amount)::numeric / NULLIF(SUM(quantity), 0), 2)
        AS weighted_average_unit_price,
    ROUND(SUM(sales_amount)::numeric / NULLIF(COUNT(DISTINCT order_number), 0), 2)
        AS average_order_value
FROM gold.fact_sales;
```

## Refresh and validation

Run `bronze.load_bronze()` after updating the source CSVs, then run `silver.load_silver()`. The Gold views read the latest committed Silver data when queried. They need no separate refresh.

**Surrogate keys can change.** Both dimensions generate keys with `ROW_NUMBER()`. Adding or removing records can renumber existing rows. Use the business identifiers when comparing separate exports over time.

After a refresh, compare the two rows below. The line counts, units and sales totals should agree.

```sql
SELECT 'Silver' AS layer, COUNT(*) AS order_lines,
       SUM(sls_quantity) AS units, SUM(sls_sales) AS sales
FROM silver.crm_sales_details
UNION ALL
SELECT 'Gold', COUNT(*), SUM(quantity), SUM(sales_amount)
FROM gold.fact_sales;
```

Check for sales lines that could not be matched to a dimension. Expect zero rows.

```sql
SELECT order_number, customer_key, product_key
FROM gold.fact_sales
WHERE customer_key IS NULL OR product_key IS NULL;
```

## Verify the deployed schema

```sql
SELECT table_name, ordinal_position, column_name, data_type,
       character_maximum_length, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_schema = 'gold'
  AND table_name IN ('dim_customers', 'dim_products', 'fact_sales')
ORDER BY table_name, ordinal_position;
```
