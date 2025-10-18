-- Calculate enrichment coverage metrics
WITH enriched_data AS (
    SELECT * FROM {{ ref('int_enriched_transactions') }}
)

SELECT
    COUNT(*) as total_unique_merchants,
    SUM(transaction_count) as total_txn_volume,
    
    -- Coverage metrics
    SUM(CASE WHEN is_enriched THEN transaction_count ELSE 0 END) as enriched_txn_count,
    SUM(CASE WHEN is_enriched THEN 1 ELSE 0 END) as enriched_unique_merchants,
    
    -- Coverage percentage
    ROUND(
        100.0 * SUM(CASE WHEN is_enriched THEN transaction_count ELSE 0 END) / 
        NULLIF(SUM(transaction_count), 0), 
        2
    ) as coverage_pct_by_volume,
    
    ROUND(
        100.0 * SUM(CASE WHEN is_enriched THEN 1 ELSE 0 END) / 
        NULLIF(COUNT(*), 0), 
        2
    ) as coverage_pct_by_merchants,
    
    -- Current timestamp
    CURRENT_TIMESTAMP() as report_generated_at
    
FROM enriched_data