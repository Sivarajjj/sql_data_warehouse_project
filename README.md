# SQL Data Warehouse Project Using PostgreSQL

## Project Overview

This project demonstrates the development of an end-to-end SQL Data Warehouse using PostgreSQL, following the Medallion Architecture with Bronze, Silver and Gold layers.

The project integrates customer relationship management (CRM) and enterprise resource planning (ERP) data from multiple CSV files into a centralized data warehouse designed for reporting, business intelligence and analytical purposes.

The main objective of this project is to develop practical data engineering skills by implementing ETL pipelines, data cleansing, data transformation, data integration, dimensional modeling and data quality validation.

This project was inspired by Data with Baraa's SQL Data Warehouse project and independently implemented using PostgreSQL.

---

## Project Objectives

- Build a modern SQL Data Warehouse using PostgreSQL.
- Implement Medallion Architecture.
- Extract and load data from multiple CSV files.
- Develop reusable ETL pipelines using stored procedures.
- Perform data cleansing and standardization.
- Handle missing, duplicate and inconsistent data.
- Integrate data from multiple source systems.
- Implement dimensional modeling using a Star Schema.
- Perform data quality and referential integrity checks.
- Prepare business-ready datasets for analytics and reporting.

---

## Tools and Technologies

| Technology | Purpose |
|---|---|
| PostgreSQL | Database management and data warehousing |
| pgAdmin 4 | SQL development and database administration |
| SQL | Data extraction, transformation and querying |
| PL/pgSQL | Stored procedures and ETL automation |
| Draw.io | Data architecture and data modeling |
| GitHub | Version control and project documentation |
| CSV Files | Source data |

---

## Data Architecture

This project follows the Medallion Architecture, consisting of three layers.

![Data Architecture](docs/data_architecture.png)

### Bronze Layer

The Bronze Layer stores raw data extracted from the source systems.

- Loads data from CRM and ERP CSV files.
- Preserves the original source data.
- Uses PostgreSQL COPY commands for data ingestion.
- Implements a full-load strategy using TRUNCATE and COPY.
- Automates data loading using stored procedures.
- Tracks execution time and inserted row counts.
- Implements exception handling.

### Silver Layer

The Silver Layer performs data cleansing, transformation and standardization to improve data quality.

- Removes duplicate customer records using ROW_NUMBER().
- Handles NULL values and empty strings.
- Removes unwanted spaces using TRIM().
- Standardizes gender, marital status and country names.
- Extracts product category IDs and product keys.
- Converts integer-based dates into DATE data types.
- Validates calendar dates and date consistency.
- Calculates historical product end dates using LEAD().
- Recalculates missing and inconsistent sales amounts.
- Validates relationships between source tables.
- Adds metadata columns for data load tracking.

### Gold Layer

The Gold Layer provides business-ready datasets for reporting and analytics.

- Integrates cleaned data from the Silver Layer.
- Implements a Star Schema.
- Creates fact and dimension views.
- Generates surrogate keys using ROW_NUMBER().
- Applies business-friendly column naming conventions.
- Resolves conflicting customer information across source systems.
- Provides centralized datasets for analytical queries.

---

## Data Flow

![Data Flow](docs/data_flow.png)

```text
              CRM & ERP
              CSV Files
                  |
                  v
          +---------------+
          | Bronze Layer  |
          |   Raw Data    |
          +---------------+
                  |
                  v
          +---------------+
          | Silver Layer  |
          | Cleaned Data  |
          +---------------+
                  |
                  v
          +---------------+
          |  Gold Layer   |
          | Business Data |
          +---------------+
                  |
                  v
       Reporting and Analytics
```

---

## Source Systems

The project integrates data from two different source systems.

### CRM — Customer Relationship Management

| Table Name | Description | Data Type |
|---|---|---|
| crm_cust_info | Customer information | Master Data |
| crm_prd_info | Current and historical product information | Master Data |
| crm_sales_details | Sales and order transactions | Transactional Data |

### ERP — Enterprise Resource Planning

| Table Name | Description | Data Type |
|---|---|---|
| erp_cust_az12 | Customer demographics | Master Data |
| erp_loc_a101 | Customer geographical information | Master Data |
| erp_px_cat_g1v2 | Product categories and subcategories | Reference Data |

---

## Integration Model

The integration model represents the relationships between CRM and ERP source tables and identifies the transformations required to establish those relationships.

![Integration Model](docs/data_integration.png)

| Source Table | Target Table | Joining Columns |
|---|---|---|
| crm_sales_details | crm_cust_info | sls_cust_id = cst_id |
| crm_sales_details | crm_prd_info | sls_prd_key = prd_key |
| crm_cust_info | erp_cust_az12 | cst_key = cid |
| crm_cust_info | erp_loc_a101 | cst_key = cid |
| crm_prd_info | erp_px_cat_g1v2 | cat_id = id |

These relationships use the cleaned and transformed keys available in the Silver Layer.

---

## Data Transformation

The following transformations are implemented in the Silver Layer.

| Table | Transformations |
|---|---|
| crm_cust_info | Deduplication, NULL ID removal, trimming and gender standardization |
| crm_prd_info | Product key extraction, category ID extraction, NULL handling and historical date correction |
| crm_sales_details | Date validation, data type conversion, sales and price recalculation |
| erp_cust_az12 | Prefix removal, birth date validation and gender standardization |
| erp_loc_a101 | Customer ID formatting, country standardization and missing value handling |
| erp_px_cat_g1v2 | Data quality validation and direct loading |

### SQL Functions and Concepts Used

- CASE WHEN
- COALESCE()
- NULLIF()
- TRIM()
- UPPER()
- REPLACE()
- SUBSTRING()
- LENGTH()
- ABS()
- CAST()
- ROW_NUMBER()
- LEAD()
- Common Table Expressions (CTEs)
- Subqueries
- LEFT JOIN
- FULL OUTER JOIN
- EXISTS and NOT EXISTS
- Aggregate Functions
- Window Functions
- Stored Procedures
- Views
- Exception Handling
- Transaction Management

---

## Data Model — Star Schema

The Gold Layer follows a Star Schema consisting of two dimension views and one fact view.

![Data Model](docs/data_model.png)

### Dimension and Fact Views

| View Name | Type | Description |
|---|---|---|
| gold.dim_customers | Dimension | Consolidated customer information from CRM and ERP |
| gold.dim_products | Dimension | Current product information and category details |
| gold.fact_sales | Fact | Sales transactions connected to customer and product dimensions |

### Data Model Relationships

| Parent View | Child View | Relationship |
|---|---|---|
| dim_customers | fact_sales | One-to-Many (1:N) |
| dim_products | fact_sales | One-to-Many (1:N) |

### Expected Record Counts

| Gold View | Total Records |
|---|---:|
| dim_customers | 18,484 |
| dim_products | 295 |
| fact_sales | 60,398 |

For detailed column descriptions, data types and business rules, refer to the [Data Catalog](docs/data_catalog.md).

---

## ETL Pipeline

This project implements a full-load ETL strategy using PostgreSQL stored procedures.

### Bronze Layer Loading

```sql
CALL bronze.load_bronze();
```

The Bronze stored procedure truncates existing Bronze tables and loads the latest data from the source CSV files.

### Silver Layer Loading

```sql
CALL silver.load_silver();
```

The Silver stored procedure truncates existing Silver tables and loads cleaned and transformed data from the Bronze Layer.

### Gold Layer Refresh

The Gold Layer uses PostgreSQL views that automatically reflect the latest committed Silver Layer data when queried.

```sql
SELECT * FROM gold.dim_customers;

SELECT * FROM gold.dim_products;

SELECT * FROM gold.fact_sales;
```

### ETL Features

- Automated data loading through stored procedures.
- Full-load strategy using TRUNCATE and INSERT or COPY.
- Individual table execution time tracking.
- Total batch execution time tracking.
- Row count monitoring using GET DIAGNOSTICS.
- Progress logging using RAISE NOTICE.
- Exception handling using PL/pgSQL.
- Transaction rollback in case of loading failures.

---

## Data Quality Checks

Data quality checks are implemented in the Silver and Gold layers to ensure data accuracy, completeness, consistency and referential integrity.

### Silver Layer Quality Checks

- NULL and duplicate key validation.
- Unwanted space detection.
- Data standardization validation.
- Invalid calendar date detection.
- Date consistency validation.
- Historical product record validation.
- Sales, quantity and price consistency.
- Referential integrity validation.
- Customer ID and product key validation.

### Gold Layer Quality Checks

- Surrogate key uniqueness.
- Business key uniqueness.
- Fact and dimension relationship validation.
- Missing foreign key detection.
- Record count reconciliation.
- Sales amount reconciliation.
- Quantity reconciliation.
- Detection of unintended record duplication after joins.

### Test Scripts

- [Silver Layer Quality Checks](tests/quality_checks_silver.sql)
- [Gold Layer Quality Checks](tests/quality_checks_gold.sql)

---

## Data Quality Issues Identified

During data profiling and transformation, the following issues were identified in the source datasets.

| Data Quality Issue | Records Affected | Action Taken |
|---|---:|---|
| Missing CRM customer IDs | 4 | Excluded invalid records |
| Duplicate CRM customer IDs | 5 distinct IDs | Retained the latest customer record |
| Invalid product date sequences | 200 | Recalculated end dates using LEAD() |
| Invalid sales order dates | 19 | Replaced invalid dates with NULL |
| Inconsistent sales and price values | 35 | Applied calculation business rules |
| Future customer birth dates | 16 | Replaced future dates with NULL |
| Missing product category references | 7 | Retained records and flagged missing references |

---

## Business Insights Supported

The Gold Layer supports analytical queries such as:

- What is the total sales revenue?
- Which products generate the highest sales?
- Which customers contribute the most revenue?
- Which countries generate the highest sales?
- Which product categories perform best?
- What is the monthly sales trend?
- What is the average order value?
- How many customers have purchased products?
- Which products have never been sold?

### Example Analytical Query

#### Total Sales by Product Category

```sql
SELECT
    P.category,
    SUM(F.sales_amount) AS total_sales,
    SUM(F.quantity) AS total_quantity
FROM gold.fact_sales AS F
LEFT JOIN gold.dim_products AS P
    ON F.product_key = P.product_key
GROUP BY P.category
ORDER BY total_sales DESC;
```

#### Total Sales by Country

```sql
SELECT
    C.country,
    SUM(F.sales_amount) AS total_sales,
    COUNT(DISTINCT F.order_number) AS total_orders
FROM gold.fact_sales AS F
LEFT JOIN gold.dim_customers AS C
    ON F.customer_key = C.customer_key
GROUP BY C.country
ORDER BY total_sales DESC;
```

#### Monthly Sales Trend

```sql
SELECT
    DATE_TRUNC('month', order_date)::DATE AS sales_month,
    SUM(sales_amount) AS total_sales,
    SUM(quantity) AS total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY sales_month
ORDER BY sales_month;
```

---

## Repository Structure

```text
sql-data-warehouse-project/
│
├── datasets/                       # Raw source datasets
│   ├── source_crm/                 # CRM CSV files
│   └── source_erp/                 # ERP CSV files
│
├── docs/                           # Project documentation
│   ├── data_architecture.png       # Data warehouse architecture
│   ├── data_flow.png               # Data flow diagram
│   ├── data_integration.png        # Source integration model
│   ├── data_model.png              # Star schema
│   ├── data_catalog.md             # Gold layer data dictionary
│   └── naming_conventions.md       # Naming standards
│
├── scripts/                        # SQL scripts
│   │
│   ├── init_database.sql           # Database initialization
│   │
│   ├── bronze/                     # Bronze layer scripts
│   │   ├── ddl_bronze.sql
│   │   └── proc_load_bronze.sql
│   │
│   ├── silver/                     # Silver layer scripts
│   │   ├── ddl_silver.sql
│   │   └── proc_load_silver.sql
│   │
│   └── gold/                       # Gold layer scripts
│       └── ddl_gold.sql
│
├── tests/                          # Data quality validation
│   ├── quality_checks_silver.sql
│   └── quality_checks_gold.sql
│
├── LICENSE
└── README.md
```

---

## Getting Started

### Prerequisites

- PostgreSQL 18
- pgAdmin 4
- Git
- Access to the source CSV files
- Required PostgreSQL database and file permissions

### Step 1. Clone the Repository

Clone this repository from GitHub or download it as a ZIP file.

### Step 2. Create the Database

```sql
CREATE DATABASE datawarehouse;
```

Connect to the newly created database and create the required schemas.

```sql
CREATE SCHEMA IF NOT EXISTS bronze;

CREATE SCHEMA IF NOT EXISTS silver;

CREATE SCHEMA IF NOT EXISTS gold;
```

### Step 3. Configure Source File Paths

Update the CSV file paths inside the Bronze stored procedure according to your PostgreSQL server's file system.

Ensure that the PostgreSQL service account has permission to access the source files.

### Step 4. Execute the Bronze Layer

Execute the PostgreSQL versions of the following scripts.

1. [ddl_bronze.sql](scripts/bronze/ddl_bronze.sql)
2. [proc_load_bronze.sql](scripts/bronze/proc_load_bronze.sql)

```sql
CALL bronze.load_bronze();
```

### Step 5. Execute the Silver Layer

1. [ddl_silver.sql](scripts/silver/ddl_silver.sql)
2. [proc_load_silver.sql](scripts/silver/proc_load_silver.sql)

```sql
CALL silver.load_silver();
```

### Step 6. Validate the Silver Layer

Execute the following test script.

- [quality_checks_silver.sql](tests/quality_checks_silver.sql)

### Step 7. Execute the Gold Layer

Create the dimension and fact views.

- [ddl_gold.sql](scripts/gold/ddl_gold.sql)

### Step 8. Validate the Gold Layer

Execute the following test script.

- [quality_checks_gold.sql](tests/quality_checks_gold.sql)

### Step 9. Query the Data Warehouse

```sql
SELECT * FROM gold.dim_customers;

SELECT * FROM gold.dim_products;

SELECT * FROM gold.fact_sales;
```

---

## PostgreSQL Implementation

The original tutorial was developed using Microsoft SQL Server. This project adapts the implementation to PostgreSQL.

| SQL Server | PostgreSQL |
|---|---|
| BULK INSERT | COPY |
| NVARCHAR | VARCHAR |
| DATETIME2 | TIMESTAMP / TIMESTAMPTZ |
| GETDATE() | CURRENT_TIMESTAMP |
| LEN() | LENGTH() |
| ISNULL() | COALESCE() for NULL replacement |
| PRINT | RAISE NOTICE |
| CREATE OR ALTER PROCEDURE | CREATE OR REPLACE PROCEDURE |
| EXEC | CALL |
| TRY...CATCH | BEGIN...EXCEPTION |
| @@ROWCOUNT | GET DIAGNOSTICS |
| DATEADD(DAY, -1, date_column) | date_column - 1 |

This implementation provided practical experience in understanding SQL dialect differences and adapting ETL logic to PostgreSQL.

---

## Skills Demonstrated

### Data Engineering

- Data warehouse architecture
- ETL pipeline development
- Data ingestion
- Data integration
- Data cleansing
- Data transformation
- Data standardization
- Data quality validation
- Data reconciliation
- ETL execution monitoring

### SQL Development

- Advanced SQL queries
- Window functions
- Common Table Expressions
- Subqueries
- Aggregate functions
- Stored procedures
- Views
- Exception handling
- Transaction management

### Data Modeling

- Medallion Architecture
- Dimensional modeling
- Star Schema
- Fact and dimension design
- Surrogate key generation
- Business key identification
- Referential integrity
- Historical data management

---

## Project Limitations

- The current implementation uses a full-load strategy and requires complete source snapshots.
- Incremental loading is not implemented.
- Gold layer surrogate keys are generated using ROW_NUMBER() and may change when source records change.
- Historical product versions are maintained in Silver, while Gold contains current product information.
- Sales calculations assume positive sales transactions without refunds or discounts.
- The ETL procedures require manual execution until a scheduling or orchestration solution is implemented.

---

## Future Enhancements

- Implement incremental data loading.
- Automate ETL pipelines using Apache Airflow.
- Implement Slowly Changing Dimensions (SCD Type 2).
- Introduce persistent surrogate keys.
- Implement centralized ETL logging tables.
- Automate data quality testing.
- Rebuild the ETL pipeline using Python and PySpark.
- Integrate cloud storage and cloud data engineering services.
- Develop interactive Power BI dashboards.
- Implement performance optimization and indexing strategies.

---

## Key Learnings

Through this project, I gained practical experience in understanding how data moves from raw source systems to business-ready analytical datasets.

I learned how to identify data quality issues, implement transformation logic, integrate multiple source systems, validate relationships and design a dimensional data model.

Implementing the project in PostgreSQL also helped me improve my problem-solving skills by adapting SQL Server-specific functions, syntax and stored procedure logic.

---

## Acknowledgements

This project was inspired by the SQL Data Warehouse project from **Data with Baraa**.

I followed the project's architectural concepts and adapted the implementation to PostgreSQL as part of my Data Engineering learning journey.

- [Data with Baraa](https://www.youtube.com/@DataWithBaraa)
- [Original SQL Data Warehouse Project](https://github.com/DataWithBaraa/sql-data-warehouse-project)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)

---

## License

This project is distributed under the MIT License.

See the [LICENSE](LICENSE) file for more information.

---

## About Me

I am an aspiring Data Engineer with a strong interest in SQL, Python, data warehousing, ETL pipelines and cloud technologies.

I am currently developing my skills through hands-on projects, independent problem-solving and continuous learning.

My goal is to build reliable, scalable and maintainable data engineering solutions that transform raw data into meaningful business information.
