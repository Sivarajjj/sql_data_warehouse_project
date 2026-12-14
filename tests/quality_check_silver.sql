/*
===============================================================================
Quality Checks: Silver Layer
===============================================================================
Script Purpose:
    This script performs data quality checks on the Silver layer to ensure
    data accuracy, consistency, completeness and referential integrity.

    It performs the following checks:
    - NULL or duplicate primary keys.
    - Unwanted spaces in string fields.
    - Data standardization and consistency.
    - Invalid or missing numerical values.
    - Invalid date sequences.
    - Historical product date consistency.
    - Referential integrity between related tables.
    - Sales, quantity and price consistency.
    - Missing customer and product references.
    - Invalid and unusual birth dates.

Usage Notes:
    - Execute these checks after loading the Silver layer.
    - Execute each validation query individually.
    - Investigate unexpected results before loading the Gold layer.
    - This script does not modify existing data.
===============================================================================
*/


-- ============================================================================
-- CHECKING ROW COUNTS OF ALL SILVER TABLES
-- ============================================================================

SELECT 'crm_cust_info' AS table_name, COUNT(*) AS total_records
FROM silver.crm_cust_info

UNION ALL

SELECT 'crm_prd_info', COUNT(*)
FROM silver.crm_prd_info

UNION ALL

SELECT 'crm_sales_details', COUNT(*)
FROM silver.crm_sales_details

UNION ALL

SELECT 'erp_cust_az12', COUNT(*)
FROM silver.erp_cust_az12

UNION ALL

SELECT 'erp_loc_a101', COUNT(*)
FROM silver.erp_loc_a101

UNION ALL

SELECT 'erp_px_cat_g1v2', COUNT(*)
FROM silver.erp_px_cat_g1v2;


-- ============================================================================
-- CHECKING SILVER.CRM_CUST_INFO
-- ============================================================================

-- Check for NULLs or duplicates in customer ID
-- Expectation: No Results

SELECT
    cst_id,
    COUNT(*)
FROM silver.crm_cust_info
GROUP BY cst_id
HAVING COUNT(*) > 1
    OR cst_id IS NULL;


-- Check for NULLs, empty strings or duplicates in customer key
-- Expectation: No Results

SELECT
    cst_key,
    COUNT(*)
FROM silver.crm_cust_info
GROUP BY cst_key
HAVING COUNT(*) > 1
    OR NULLIF(TRIM(cst_key), '') IS NULL;


-- Check for unwanted spaces
-- Expectation: No Results

SELECT
    cst_key,
    cst_firstname,
    cst_lastname
FROM silver.crm_cust_info
WHERE cst_key != TRIM(cst_key)
   OR cst_firstname != TRIM(cst_firstname)
   OR cst_lastname != TRIM(cst_lastname);


-- Check marital status standardization
-- Expectation: MARRIED, SINGLE, N/A

SELECT DISTINCT
    cst_marital_status
FROM silver.crm_cust_info;


-- Check gender standardization
-- Expectation: MALE, FEMALE, N/A

SELECT DISTINCT
    cst_gndr
FROM silver.crm_cust_info;


-- Check for unexpected marital status and gender values
-- Expectation: No Results

SELECT *
FROM silver.crm_cust_info
WHERE cst_marital_status NOT IN ('MARRIED', 'SINGLE', 'N/A')
   OR cst_marital_status IS NULL
   OR cst_gndr NOT IN ('MALE', 'FEMALE', 'N/A')
   OR cst_gndr IS NULL;


-- ============================================================================
-- CHECKING SILVER.CRM_PRD_INFO
-- ============================================================================

-- Check for NULLs or duplicates in product ID
-- Expectation: No Results

SELECT
    prd_id,
    COUNT(*)
FROM silver.crm_prd_info
GROUP BY prd_id
HAVING COUNT(*) > 1
    OR prd_id IS NULL;


-- Check for NULLs and empty product keys
-- Expectation: No Results

SELECT
    prd_id,
    prd_key,
    cat_id
FROM silver.crm_prd_info
WHERE NULLIF(TRIM(prd_key), '') IS NULL
   OR NULLIF(TRIM(cat_id), '') IS NULL;


-- Check for unwanted spaces
-- Expectation: No Results

SELECT
    prd_key,
    prd_nm,
    cat_id
FROM silver.crm_prd_info
WHERE prd_key != TRIM(prd_key)
   OR prd_nm != TRIM(prd_nm)
   OR cat_id != TRIM(cat_id);


-- Check for NULL or negative product costs
-- Expectation: No Results

SELECT
    prd_id,
    prd_cost
FROM silver.crm_prd_info
WHERE prd_cost IS NULL
   OR prd_cost < 0;


-- Check product line standardization
-- Expectation: MOUNTAIN, ROAD, OTHER SALES, TOURING, N/A

SELECT DISTINCT
    prd_line
FROM silver.crm_prd_info;


-- Check for unexpected product line values
-- Expectation: No Results

SELECT *
FROM silver.crm_prd_info
WHERE prd_line NOT IN (
    'MOUNTAIN',
    'ROAD',
    'OTHER SALES',
    'TOURING',
    'N/A'
)
OR prd_line IS NULL;


-- Check for invalid date sequences
-- Expectation: No Results

SELECT
    prd_id,
    prd_key,
    prd_start_dt,
    prd_end_dt
FROM silver.crm_prd_info
WHERE prd_start_dt > prd_end_dt
   OR prd_start_dt IS NULL;


-- Check historical product date consistency
-- Business rule: End date = Next start date - 1 day
-- Expectation: No Results

WITH product_history AS (
    SELECT
        prd_id,
        prd_key,
        prd_start_dt,
        prd_end_dt,
        LEAD(prd_start_dt) OVER (
            PARTITION BY prd_key
            ORDER BY prd_start_dt, prd_id
        ) AS next_start_dt
    FROM silver.crm_prd_info
)
SELECT *
FROM product_history
WHERE prd_end_dt IS DISTINCT FROM (next_start_dt - 1);


-- Check for multiple active records for the same product
-- Expectation: No Results

SELECT
    prd_key,
    COUNT(*) AS active_records
FROM silver.crm_prd_info
WHERE prd_end_dt IS NULL
GROUP BY prd_key
HAVING COUNT(*) > 1;


-- Check referential integrity with ERP product categories
-- Review unmatched product category IDs

SELECT
    p.cat_id,
    COUNT(*) AS product_count
FROM silver.crm_prd_info AS p
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.erp_px_cat_g1v2 AS e
    WHERE p.cat_id = e.id
)
GROUP BY p.cat_id;


-- ============================================================================
-- CHECKING SILVER.CRM_SALES_DETAILS
-- ============================================================================

-- Check for NULLs and empty strings
-- Expectation: No Results

SELECT *
FROM silver.crm_sales_details
WHERE sls_ord_num IS NULL
   OR TRIM(sls_ord_num) = ''
   OR sls_prd_key IS NULL
   OR TRIM(sls_prd_key) = ''
   OR sls_cust_id IS NULL;


-- Check for unwanted spaces
-- Expectation: No Results

SELECT
    sls_ord_num,
    sls_prd_key
FROM silver.crm_sales_details
WHERE sls_ord_num != TRIM(sls_ord_num)
   OR sls_prd_key != TRIM(sls_prd_key);


-- Check for duplicate order and product combinations
-- Review according to the order-line business rules

SELECT
    sls_ord_num,
    sls_prd_key,
    COUNT(*) AS total_records
FROM silver.crm_sales_details
GROUP BY
    sls_ord_num,
    sls_prd_key
HAVING COUNT(*) > 1;


-- Check referential integrity with customer information
-- Expectation: No Results

SELECT *
FROM silver.crm_sales_details AS s
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_cust_info AS c
    WHERE s.sls_cust_id = c.cst_id
);


-- Check referential integrity with product information
-- Expectation: No Results

SELECT *
FROM silver.crm_sales_details AS s
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_prd_info AS p
    WHERE s.sls_prd_key = p.prd_key
);


-- Check for missing dates after transformation
-- Review NULL values resulting from invalid source dates

SELECT
    COUNT(*) FILTER (
        WHERE sls_order_dt IS NULL
    ) AS missing_order_dates,

    COUNT(*) FILTER (
        WHERE sls_ship_dt IS NULL
    ) AS missing_shipping_dates,

    COUNT(*) FILTER (
        WHERE sls_due_dt IS NULL
    ) AS missing_due_dates

FROM silver.crm_sales_details;


-- Check for invalid date sequences
-- Business rules:
-- Order date must be earlier than or equal to shipping date
-- Order date must be earlier than or equal to due date
-- Expectation: No Results

SELECT
    sls_ord_num,
    sls_order_dt,
    sls_ship_dt,
    sls_due_dt
FROM silver.crm_sales_details
WHERE sls_order_dt > sls_ship_dt
   OR sls_order_dt > sls_due_dt;


-- Check data consistency between sales, quantity and price
-- Business rules:
-- Sales = Quantity * Price
-- Sales, quantity and price must be positive
-- Expectation: No Results

SELECT
    sls_ord_num,
    sls_sales,
    sls_quantity,
    sls_price,
    sls_quantity * sls_price AS calculated_sales
FROM silver.crm_sales_details
WHERE sls_sales != sls_quantity * sls_price
   OR sls_sales IS NULL
   OR sls_quantity IS NULL
   OR sls_price IS NULL
   OR sls_sales <= 0
   OR sls_quantity <= 0
   OR sls_price <= 0;


-- ============================================================================
-- CHECKING SILVER.ERP_CUST_AZ12
-- ============================================================================

-- Check for NULLs, empty strings or duplicate customer IDs
-- Expectation: No Results

SELECT
    cid,
    COUNT(*)
FROM silver.erp_cust_az12
GROUP BY cid
HAVING COUNT(*) > 1
    OR NULLIF(TRIM(cid), '') IS NULL;


-- Check for remaining NAS prefixes and unwanted spaces
-- Expectation: No Results

SELECT cid
FROM silver.erp_cust_az12
WHERE cid LIKE 'NAS%'
   OR cid != TRIM(cid);


-- Check referential integrity with CRM customers
-- Expectation: No Results

SELECT *
FROM silver.erp_cust_az12 AS e
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_cust_info AS c
    WHERE e.cid = c.cst_key
);


-- Check for future birth dates
-- Expectation: No Results

SELECT
    cid,
    bdate
FROM silver.erp_cust_az12
WHERE bdate > CURRENT_DATE;


-- Identify unusually old birth dates
-- Review customers older than 100 years

SELECT
    cid,
    bdate,
    EXTRACT(YEAR FROM AGE(CURRENT_DATE, bdate)) AS customer_age
FROM silver.erp_cust_az12
WHERE bdate < CURRENT_DATE - INTERVAL '100 years';


-- Check minimum and maximum birth dates

SELECT
    MIN(bdate) AS oldest_birth_date,
    MAX(bdate) AS latest_birth_date
FROM silver.erp_cust_az12;


-- Check for missing birth dates

SELECT
    COUNT(*) AS missing_birth_dates
FROM silver.erp_cust_az12
WHERE bdate IS NULL;


-- Check gender standardization
-- Expectation: MALE, FEMALE, N/A

SELECT DISTINCT
    gen
FROM silver.erp_cust_az12;


-- Check for unexpected gender values
-- Expectation: No Results

SELECT *
FROM silver.erp_cust_az12
WHERE gen NOT IN ('MALE', 'FEMALE', 'N/A')
   OR gen IS NULL;


-- ============================================================================
-- CHECKING SILVER.ERP_LOC_A101
-- ============================================================================

-- Check for NULLs, empty strings or duplicate customer IDs
-- Expectation: No Results

SELECT
    cid,
    COUNT(*)
FROM silver.erp_loc_a101
GROUP BY cid
HAVING COUNT(*) > 1
    OR NULLIF(TRIM(cid), '') IS NULL;


-- Check for remaining hyphens and unwanted spaces
-- Expectation: No Results

SELECT cid
FROM silver.erp_loc_a101
WHERE cid LIKE '%-%'
   OR cid != TRIM(cid);


-- Check referential integrity with CRM customers
-- Expectation: No Results

SELECT *
FROM silver.erp_loc_a101 AS l
WHERE NOT EXISTS (
    SELECT 1
    FROM silver.crm_cust_info AS c
    WHERE l.cid = c.cst_key
);


-- Check for NULLs, empty strings and unwanted spaces
-- Expectation: No Results

SELECT cntry
FROM silver.erp_loc_a101
WHERE cntry IS NULL
   OR TRIM(cntry) = ''
   OR cntry != TRIM(cntry);


-- Check country standardization
-- Expectation: No Results

SELECT DISTINCT
    cntry
FROM silver.erp_loc_a101
WHERE cntry IN ('US', 'USA', 'DE');


-- Check distinct country names and customer distribution

SELECT
    cntry,
    COUNT(*) AS total_customers
FROM silver.erp_loc_a101
GROUP BY cntry
ORDER BY cntry;


-- ============================================================================
-- CHECKING SILVER.ERP_PX_CAT_G1V2
-- ============================================================================

-- Check for NULLs, empty strings or duplicate category IDs
-- Expectation: No Results

SELECT
    id,
    COUNT(*)
FROM silver.erp_px_cat_g1v2
GROUP BY id
HAVING COUNT(*) > 1
    OR NULLIF(TRIM(id), '') IS NULL;


-- Check for unwanted spaces
-- Expectation: No Results

SELECT *
FROM silver.erp_px_cat_g1v2
WHERE id != TRIM(id)
   OR cat != TRIM(cat)
   OR subcat != TRIM(subcat)
   OR maintenance != TRIM(maintenance);


-- Check for NULLs and empty strings
-- Expectation: No Results

SELECT *
FROM silver.erp_px_cat_g1v2
WHERE NULLIF(TRIM(cat), '') IS NULL
   OR NULLIF(TRIM(subcat), '') IS NULL
   OR NULLIF(TRIM(maintenance), '') IS NULL;


-- Check maintenance standardization
-- Expectation: Yes, No

SELECT DISTINCT
    maintenance
FROM silver.erp_px_cat_g1v2;


-- Check for unexpected maintenance values
-- Expectation: No Results

SELECT *
FROM silver.erp_px_cat_g1v2
WHERE maintenance NOT IN ('Yes', 'No')
   OR maintenance IS NULL;


-- Check distinct product categories

SELECT DISTINCT
    cat
FROM silver.erp_px_cat_g1v2;


-- Check distinct product subcategories

SELECT DISTINCT
    subcat
FROM silver.erp_px_cat_g1v2;


-- ============================================================================
-- CROSS-TABLE REFERENTIAL INTEGRITY CHECKS
-- ============================================================================

-- Check for unmatched customer IDs across CRM and ERP tables
-- Expectation: No Results for the current dataset

SELECT
    c.cst_key AS crm_customer_id,
    e.cid AS erp_customer_id,
    l.cid AS erp_location_id
FROM silver.crm_cust_info AS c

FULL OUTER JOIN silver.erp_cust_az12 AS e
    ON c.cst_key = e.cid

FULL OUTER JOIN silver.erp_loc_a101 AS l
    ON COALESCE(c.cst_key, e.cid) = l.cid

WHERE c.cst_key IS NULL
   OR e.cid IS NULL
   OR l.cid IS NULL;


-- Check gender consistency between CRM and ERP
-- Review conflicting gender values before Gold layer integration

SELECT
    c.cst_id,
    c.cst_key,
    c.cst_gndr AS crm_gender,
    e.gen AS erp_gender

FROM silver.crm_cust_info AS c

INNER JOIN silver.erp_cust_az12 AS e
    ON c.cst_key = e.cid

WHERE c.cst_gndr != e.gen
  AND c.cst_gndr != 'N/A'
  AND e.gen != 'N/A';


-- ============================================================================
-- END OF SILVER LAYER QUALITY CHECKS
-- ============================================================================
