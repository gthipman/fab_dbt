-- Smart enrichment for unbalanced rule distribution
-- Strategy: Process top merchants thoroughly, rest get basic matching

WITH transactions AS (
    SELECT *,
        ROW_NUMBER() OVER (ORDER BY transaction_count DESC) as volume_rank
    FROM {{ ref('stg_fab_transactions') }}
),

-- Top 500 merchants get full enrichment (covers ~50% of volume)
top_merchants AS (
    SELECT * FROM transactions WHERE volume_rank <= 500
),

-- Mid 500 merchants (501-1000) get medium enrichment
mid_merchants AS (
    SELECT * FROM transactions WHERE volume_rank BETWEEN 501 AND 1000
),

-- Rest get basic enrichment
tail_merchants AS (
    SELECT * FROM transactions WHERE volume_rank > 1000
),

-- === TOP MERCHANTS: Use all Level 5-20 rules ===
top_rules AS (
    SELECT * 
    FROM FAB_INIT_SET.PUBLIC_SEEDS.MERCHANT_RULES
    WHERE level BETWEEN 5 AND 100
      AND pattern NOT LIKE '%(?:%'
      AND pattern NOT LIKE '%(?!%'
      AND pattern NOT LIKE '%(?=%'
      AND pattern NOT LIKE '%(?<=%'
),

top_matches AS (
    SELECT
        t.*,
        r.level,
        r.merchant_name,
        r.category,
        r.pattern,
        ROW_NUMBER() OVER (PARTITION BY t.row_id ORDER BY r.level) as match_rank
    FROM top_merchants t
    CROSS JOIN top_rules r
    WHERE REGEXP_LIKE(t.merchant_description_clean, r.pattern, 'i')
),

top_best AS (
    SELECT * FROM top_matches WHERE match_rank = 1
),

-- === MID MERCHANTS: Use Level 5-10 only ===
mid_rules AS (
    SELECT * 
    FROM FAB_INIT_SET.PUBLIC_SEEDS.MERCHANT_RULES
    WHERE level BETWEEN 5 AND 10
      AND pattern NOT LIKE '%(?:%'
      AND pattern NOT LIKE '%(?!%'
      AND pattern NOT LIKE '%(?=%'
      AND pattern NOT LIKE '%(?<=%'
    LIMIT 5000  -- Cap at 5000 most important rules
),

mid_matches AS (
    SELECT
        t.*,
        r.level,
        r.merchant_name,
        r.category,
        r.pattern,
        ROW_NUMBER() OVER (PARTITION BY t.row_id ORDER BY r.level) as match_rank
    FROM mid_merchants t
    CROSS JOIN mid_rules r
    WHERE REGEXP_LIKE(t.merchant_description_clean, r.pattern, 'i')
),

mid_best AS (
    SELECT * FROM mid_matches WHERE match_rank = 1
),

-- === TAIL MERCHANTS: Simple category matching by MCC ===
tail_enriched AS (
    SELECT
        t.*,
        999 as level,
        t.merchant_description as merchant_name,
        CASE 
            WHEN t.MCC IN ('5411', '5412', '5499') THEN 'Groceries'
            WHEN t.MCC IN ('4121', '4111') THEN 'Transport'
            WHEN t.MCC IN ('5814', '5812', '5813') THEN 'Dining'
            WHEN t.MCC IN ('4814', '4899') THEN 'Bills'
            WHEN t.MCC IN ('9399', '9311') THEN 'Bills'
            WHEN t.MCC IN ('5813', '5921') THEN 'Entertainment'
            WHEN t.MCC IN ('5541', '5542') THEN 'Transport'
            WHEN t.MCC IN ('5912', '5976') THEN 'Health'
            ELSE 'Others'
        END as category,
        NULL as pattern
    FROM tail_merchants t
),

-- Combine all groups
all_matches AS (
    SELECT row_id, level, merchant_name, category, pattern, 'Top500' as segment FROM top_best
    UNION ALL
    SELECT row_id, level, merchant_name, category, pattern, 'Mid500' as segment FROM mid_best
    UNION ALL
    SELECT row_id, level, merchant_name, category, pattern, 'Tail_MCC' as segment FROM tail_enriched
),

-- Final output
final AS (
    SELECT
        t.MONTH_YEAR,
        t.MCC,
        t.domestic_flag,
        t.merchant_description,
        t.transaction_count,
        t.merchant_description_clean,
        t.transaction_month,
        t.row_id,
        COALESCE(m.merchant_name, t.merchant_description) as enriched_merchant_name,
        COALESCE(m.category, 'Uncategorized') as enriched_category,
        m.level as matched_level,
        m.pattern as matched_pattern,
        m.segment as match_segment,
        CASE WHEN m.merchant_name IS NOT NULL THEN TRUE ELSE FALSE END as is_enriched,
        CASE 
            WHEN m.segment = 'Tail_MCC' THEN 'MCC_Fallback'
            ELSE 'Pattern'
        END as enrichment_method
    FROM transactions t
    LEFT JOIN all_matches m ON t.row_id = m.row_id
)

SELECT * FROM final