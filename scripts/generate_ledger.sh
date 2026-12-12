#!/usr/bin/env bash
# CARD_NUMBER=4111-2222-3333-4444

target_dir="${1:-batches}"
maintainer_id="241008738"
high_value_limit=900

if [[ ! -d "$target_dir" ]]; then
    echo "Directory not found" >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)

if (( ${#csv_files[@]} == 0 )); then
    echo "No CSV files found" >&2
    exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

declare -A cat_tx
declare -A cat_approved
declare -A cat_issues

for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do

        ((total_tx++))
        ((cat_tx["$category"]++))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
            ((cat_approved["$category"] += amount))

        elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((total_issues++))
            ((cat_issues["$category"]++))
        fi

        if (( amount > high_value_limit )); then
            ((high_value_tx++))
        fi

    done < "$filepath"
done

echo "# Payment Ledger Audit Report"
echo "- Maintainer ID: $maintainer_id"
echo "- Total Transactions: $total_tx"
echo "- Approved Volume: \$$approved_volume"
echo "- Flagged or Declined: $total_issues"
echo "- High-Value Transactions (>$high_value_limit): $high_value_tx"
echo
echo "## Breakdown by Category"

for category in "${!cat_tx[@]}"; do

    issues=${cat_issues[$category]:-0}
    approved=${cat_approved[$category]:-0}

    if (( issues > 0 )); then
        label="REVIEW"
    else
        label="CLEAR"
    fi

    echo "- $category: ${cat_tx[$category]} transactions (\$$approved approved, $issues issues) [$label]"

done | sort
