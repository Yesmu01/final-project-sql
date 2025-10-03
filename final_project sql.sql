CREATE DATABASE transactions;
UPDATE customer_info SET Gender = NULL WHERE Gender = '';
UPDATE customer_info SET Age = NULL WHERE Age = '';
ALTER TABLE customer_info MODIFY Age INT NULL;

SELECT * FROM customer_info;
SELECT * FROM transactions_info;

CREATE TABLE transactions_info
( date_new DATE,
id_check INT,
ID_client INT,
Count_products DECIMAL(10,3),
Sum_payment DECIMAL(10,2)
);

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\TRANSACTIONS.csv"
INTO TABLE transactions_info
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE 'secure_file_priv';

WITH filtered_transactions AS (
    SELECT 
        ID_client,
        MONTH(date_new) AS month_date,
        COUNT(*) AS ops_per_month,
        SUM(Sum_payment) AS sum_per_month,
        AVG(Sum_payment) AS avg_check_per_month
    FROM transactions_info
    WHERE date_new >= '2015-06-01' 
      AND date_new < '2016-06-01'
    GROUP BY ID_client, month_date
),

active_clients AS (
    SELECT 
        ID_client,
        COUNT(DISTINCT month_date) AS active_months
    FROM filtered_transactions
    GROUP BY ID_client
    HAVING COUNT(DISTINCT month_date) = 12
)

SELECT 
    t.ID_client,
    COUNT(*) AS total_operations,                       
    AVG(t.Sum_payment) AS avg_check_overall,             
    SUM(t.Sum_payment) / 12 AS avg_monthly_revenue     
FROM transactions_info t
JOIN active_clients a ON t.ID_client = a.ID_client
WHERE t.date_new >= '2015-06-01' 
  AND t.date_new < '2016-06-01'
GROUP BY t.ID_client;


WITH monthly_data AS (
    SELECT
        MONTH(t.date_new) AS month_date,
        t.ID_client,
        c.Gender,
        COUNT(*) AS operations_count,
        SUM(t.Sum_payment) AS total_sum
    FROM transactions_info t
    LEFT JOIN customer_info c ON t.ID_client = c.ID_client
    WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
    GROUP BY 1, 2, 3
),

year_totals AS (
    SELECT
        SUM(total_sum) AS total_year_sum,
        SUM(operations_count) AS total_year_ops
    FROM monthly_data
)

SELECT
    month_date,
    SUM(total_sum) / SUM(operations_count) AS avg_check,
    SUM(operations_count) / COUNT(DISTINCT ID_client) AS avg_ops_per_client,
    COUNT(DISTINCT ID_client) AS active_clients,
    SUM(operations_count) / yt.total_year_ops AS ops_share_of_year,
    SUM(total_sum) / yt.total_year_sum AS sum_share_of_year,
    
    SUM(CASE WHEN Gender = 'M' THEN 1 ELSE 0 END) * 1.0 / COUNT(DISTINCT ID_client) AS male_share,
    SUM(CASE WHEN Gender = 'F' THEN 1 ELSE 0 END) * 1.0 / COUNT(DISTINCT ID_client) AS female_share,
    SUM(CASE WHEN Gender IS NULL THEN 1 ELSE 0 END) * 1.0 / COUNT(DISTINCT ID_client) AS na_share,
    
    SUM(CASE WHEN Gender = 'M' THEN total_sum ELSE 0 END) * 1.0 / SUM(total_sum) AS male_sum_share,
    SUM(CASE WHEN Gender = 'F' THEN total_sum ELSE 0 END) * 1.0 / SUM(total_sum) AS female_sum_share,
    SUM(CASE WHEN Gender IS NULL THEN total_sum ELSE 0 END) * 1.0 / SUM(total_sum) AS na_sum_share

FROM monthly_data
CROSS JOIN year_totals yt
GROUP BY month_date, yt.total_year_sum, yt.total_year_ops
ORDER BY month_date;



WITH trans_enriched AS (
    SELECT
        t.ID_client,
        t.Sum_payment,
        t.date_new,
        c.Age,
        CASE
            WHEN c.Age IS NULL OR c.Age = 0 THEN 'Unknown'
            WHEN c.Age < 10 THEN '0-9'
            WHEN c.Age < 20 THEN '10-19'
            WHEN c.Age < 30 THEN '20-29'
            WHEN c.Age < 40 THEN '30-39'
            WHEN c.Age < 50 THEN '40-49'
            WHEN c.Age < 60 THEN '50-59'
            WHEN c.Age < 70 THEN '60-69'
            ELSE '70+'
        END AS Age_Group,
        CONCAT(YEAR(t.date_new), '-Q', QUARTER(t.date_new)) AS Quarter
    FROM transactions_info t
    LEFT JOIN customer_info c ON t.ID_client = c.ID_client
),

total_stats AS (
    SELECT
        Age_Group,
        COUNT(*) AS total_operations,
        SUM(Sum_payment) AS total_amount
    FROM trans_enriched
    GROUP BY Age_Group
),

quarterly_stats AS (
    SELECT
        Quarter,
        Age_Group,
        COUNT(*) AS operations_in_quarter,
        SUM(Sum_payment) AS sum_in_quarter,
        AVG(Sum_payment) AS avg_check_quarter
    FROM trans_enriched
    GROUP BY Quarter, Age_Group
),

totals_per_quarter AS (
    SELECT
        Quarter,
        COUNT(*) AS total_ops_quarter,
        SUM(Sum_payment) AS total_sum_quarter
    FROM trans_enriched
    GROUP BY Quarter
)

SELECT
    q.Quarter,
    q.Age_Group,
    q.operations_in_quarter,
    q.sum_in_quarter,
    q.avg_check_quarter,
    ROUND(q.operations_in_quarter / t.total_ops_quarter * 100, 2) AS ops_share_percent,
    ROUND(q.sum_in_quarter / t.total_sum_quarter * 100, 2) AS sum_share_percent
FROM quarterly_stats q
JOIN totals_per_quarter t USING (Quarter)
ORDER BY q.Quarter, q.Age_Group;
