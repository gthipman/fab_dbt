-- Final enriched transaction output with all details
SELECT
    merchant_description,
    merchant_description_clean,
    enriched_merchant_name,
    enriched_category,
    matched_level,
    matched_pattern,
    transaction_count,
    transaction_month,
    MCC,
    domestic_flag,
    is_enriched,
    enrichment_method,
    
    -- Add priority for unmatched merchants
    CASE 
        WHEN NOT is_enriched THEN transaction_count 
        ELSE 0 
    END as unmatched_priority,
    
    CURRENT_TIMESTAMP() as enriched_at

FROM {{ ref('int_enriched_transactions') }}
ORDER BY is_enriched ASC, transaction_count DESC