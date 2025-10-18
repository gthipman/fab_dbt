-- Clean and standardize raw FAB transaction data
SELECT
    MONTH_YEAR,
    MCC,
    DOMESTICFLAG as domestic_flag,
    MERCH_NAME as merchant_description,
    TXN_COUNT as transaction_count,
    UPPER(TRIM(MERCH_NAME)) as merchant_description_clean,
    TO_DATE(MONTH_YEAR, 'MON-YYYY') as transaction_month,
    ROW_NUMBER() OVER (ORDER BY TXN_COUNT DESC) as row_id
FROM {{ source('fab_raw', 'FAB_ENRICHMENT') }}
