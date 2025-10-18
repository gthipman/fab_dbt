#!/usr/bin/env python3
"""
Convert FAB merchant enrichment JSON rulebook to dbt seed CSV format
"""
import json
import csv
import sys

def parse_fab_rules(json_file, output_csv):
    """Parse FAB JSON rulebook and create CSV for dbt seed"""
    
    with open(json_file, 'r', encoding='utf-8') as f:
        data = json.load(f)
    
    rules = []
    
    for item in data.get('docs', []):
        # Skip comments
        if item.get('doc_type') == 'comment':
            continue
            
        # Process dict_filter entries
        if item.get('doc_type') == 'dict_filter':
            level = item.get('level', 999)
            category = item.get('category', 'Uncategorized')
            match_type = item.get('type', 'regexp')
            pattern = item.get('match', '')
            country = item.get('country', '')
            bank = item.get('bank', '')
            movement = item.get('movement', '')
            
            # Get metadata
            meta = item.get('meta', {})
            name = meta.get('name_en', '')
            image_file = meta.get('image_file', '')
            website = meta.get('website', '')
            instagram = meta.get('instagram', '')
            
            # Get MCC selector if exists
            mcc_codes = []
            selectors = item.get('selector', [])
            for selector in selectors:
                if selector.get('field_name') == 'merchant_code':
                    mcc_pattern = selector.get('match', '')
                    # Extract MCC codes from regex pattern like ^(5411|5412)$
                    mcc_pattern = mcc_pattern.replace('^', '').replace('$', '')
                    mcc_pattern = mcc_pattern.replace('(', '').replace(')', '')
                    mcc_codes = mcc_pattern.split('|')
            
            # Convert pattern based on type
            if match_type == 'regexp':
                # Keep regex pattern as-is but ensure it works in Snowflake
                dbt_pattern = pattern
            elif match_type == 'literal':
                # Convert literal to regex
                dbt_pattern = f'.*{pattern}.*'
            else:
                dbt_pattern = pattern
            
            rules.append({
                'level': level,
                'pattern': dbt_pattern,
                'match_type': match_type,
                'merchant_name': name if name else category,
                'category': category,
                'mcc_codes': '|'.join(mcc_codes) if mcc_codes else '',
                'country': country,
                'bank': bank,
                'movement': movement,
                'image_file': image_file,
                'website': website,
                'instagram': instagram,
                'original_pattern': pattern  # Keep original for export
            })
    
    # Sort by level (lower level = higher priority)
    rules.sort(key=lambda x: x['level'])
    
    # Write to CSV
    with open(output_csv, 'w', newline='', encoding='utf-8') as f:
        fieldnames = ['level', 'pattern', 'match_type', 'merchant_name', 'category', 
                     'mcc_codes', 'country', 'bank', 'movement', 'image_file', 
                     'website', 'instagram', 'original_pattern']
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rules)
    
    print(f"✅ Converted {len(rules)} rules from {json_file} to {output_csv}")
    print(f"   Levels found: {sorted(set(r['level'] for r in rules))}")
    print(f"   Categories: {sorted(set(r['category'] for r in rules))}")

if __name__ == '__main__':
    if len(sys.argv) != 3:
        print("Usage: python convert_fab_rules.py input.json output.csv")
        sys.exit(1)
    
    parse_fab_rules(sys.argv[1], sys.argv[2])
