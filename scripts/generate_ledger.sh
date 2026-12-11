#!/usr/bin/env bash

LEDGER_DIR="${1:-batches}"
MAINTAINER_ID="241009373"
LIMIT=650

if [[ ! -d "$LEDGER_DIR" ]]; then
  echo "Error: directory $LEDGER_DIR not found" >&2
  exit 1
fi
if ! ls "$LEDGER_DIR"/*.csv > /dev/null 2>&1; then echo "Error: no CSV files in $LEDGER_DIR" >&2; exit 1; fi

total=0
approved_volume=0
issues=0
high_value=0

declare -A cat_count
declare -A cat_approved
declare -A cat_issues

for file in "$LEDGER_DIR"/*.csv; do
  [[ -e "$file" ]] || continue
  while IFS=, read -r tx_id category status amount extra; do
    [[ "$tx_id" == "TX_ID" ]] && continue
    [[ -z "$tx_id" ]] && continue
    total=$((total + 1))
    cat_count["$category"]=$(( ${cat_count["$category"]:-0} + 1 ))
    if [[ "$status" == "APPROVED" ]]; then
      approved_volume=$((approved_volume + amount))
      cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
    else
      issues=$((issues + 1))
      cat_issues["$category"]=$(( ${cat_issues["$category"]:-0} + 1 ))
    fi
    if (( amount > LIMIT )); then
      high_value=$((high_value + 1))
    fi
  done < "$file"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $MAINTAINER_ID"
echo "-Total Transactions: $total"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$LIMIT): $high_value"
echo ""
echo "## Breakdown by Category"
for category in $(printf '%s\n' "${!cat_count[@]}" | sort); do
  c=${cat_count["$category"]}
  a=${cat_approved["$category"]:-0}
  i=${cat_issues["$category"]:-0}
  if (( i > 0 )); then flag="REVIEW"; else flag="CLEAR"; fi
  echo "-$category: $c transactions (\$$a approved, $i issues) [$flag]"
done
