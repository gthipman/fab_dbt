#!/usr/bin/env python3
"""
Export dbt enrichment rules back to FAB JSON rulebook format
"""
import json
import csv
import sys
from datetime import datetime

def export_to_fab_json(csv_file, output_json):
    """Convert dbt seed CSV back to FAB JSON rulebook format"""
    
    rules = []
    
    with open(csv_file, 'r', encoding='utf-8') as f:
        reader = csv.DictReader(f)
        for row in reader:
            # Build selector for MCC codes if present
            selectors = []
            if row.get('mcc_codes') and row['mcc_codes'].strip():
                mcc_list = row['mcc_codes'].split('|')
                mcc_pattern = '^(' + '|'.join(mcc_list) + ')$'
                selectors.append({
                    "field_name": "merchant_code",
                    "type": "regexp",
                    "match": mcc_pattern
                })
            
            # Build metadata
            meta = {
                "name_en": row.get('merchant_name', ''),
                "image_file": row.get('image_file', '')
            }
            
            if row.get('website'):
                meta['website'] = row['website']
            if row.get('instagram'):
                meta['instagram'] = row['instagram']
            
            # Build the rule entry
            rule = {
                "doc_type": "dict_filter",
                "level": int(row.get('level', 999)),
                "country": row.get('country', ''),
                "bank": row.get('bank', ''),
                "movement": row.get('movement', ''),
                "field": "description",
                "type": row.get('match_type', 'regexp'),
                "match": row.get('original_pattern', row.get('pattern', '')),
                "category": row.get('category', 'Uncategorized'),
                "meta": meta
            }
            
            # Add selector if present
            if selectors:
                rule['selector'] = selectors
            
            rules.append(rule)
    
    # Create the final JSON structure
    output = {
        "docs": [
            {
                "doc_type": "comment",
                "_comment": f"[EXPORTED] Generated from dbt on {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
                "meta": {"name_en": ""}
            }
        ] + rules
    }
    
    # Write JSON
    with open(output_json, 'w', encoding='utf-8') as f:
        json.dump(output, f, indent=2, ensure_ascii=False)
    
    print(f"✅ Exported {len(rules)} rules to {output_json}")
    print(f"   Format: FAB JSON rulebook")
    print(f"   Ready for: Git commit, MongoDB import, or production use")

if __name__ == '__main__':
    if len(sys.argv) != 3:
        print("Usage: python export_to_fab_json.py enriched_rules.csv output.json")
        sys.exit(1)
    
    export_to_fab_json(sys.argv[1], sys.argv[2])
