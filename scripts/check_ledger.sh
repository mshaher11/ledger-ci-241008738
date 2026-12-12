#!/usr/bin/env bash

failures=0
shopt -s nullglob

# Phase 1 - Structure
check_structure() {
    local dir

    for dir in batches scripts tests/sample_batches; do
        if [[ ! -d "$dir" ]]; then
            echo "[FAIL] Missing directory: $dir" >&2
            ((failures++))
        fi
    done

    if [[ ! -f tests/expected_output.txt ]]; then
        echo "[FAIL] Missing expected output" >&2
        ((failures++))
    fi
}

# Phase 2 - Script Hygiene and Syntax
check_scripts() {
    local script first_line

    for script in scripts/*.sh; do
        first_line=$(head -n 1 "$script")

        if [[ "$first_line" != '#!/usr/bin/env bash' &&
              "$first_line" != '#!/bin/bash' ]]; then
            echo "[FAIL] Invalid shebang: $script" >&2
            ((failures++))
        fi

        if [[ ! -x "$script" ]]; then
            echo "[FAIL] Not executable: $script" >&2
            ((failures++))
        fi

        if ! bash -n "$script"; then
            echo "[FAIL] Syntax error: $script" >&2
            ((failures++))
        fi
    done
}

# Phase 3 - Secret Scan
check_secrets() {
    local result

    grep -rnE --exclude="check_ledger.sh" \
    'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/ > /dev/null

    result=$?

    if (( result != 1 )); then
        echo "[FAIL] Secret detected or scan error" >&2
        ((failures++))
    fi
}

# Phase 4 - CSV Validation
check_batches() {
    local file tx_id category status amount extra
    local files=(batches/*.csv)

    if (( ${#files[@]} == 0 )); then
        echo "[FAIL] No CSV files" >&2
        ((failures++))
    fi

    for file in "${files[@]}"; do

        if [[ ! -s "$file" ]]; then
            echo "[FAIL] Empty file: $file" >&2
            ((failures++))
            continue
        fi

        if grep -qE '^[^,]*,[^,]*,[^,]*,[^,]*,' "$file"; then
            echo "[FAIL] Extra columns: $file" >&2
            ((failures++))
        fi

        while IFS=, read -r tx_id category status amount extra ||
              [[ -n "$tx_id$category$status$amount$extra" ]]; do

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "[FAIL] Invalid columns in $file" >&2
                ((failures++))
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "[FAIL] Invalid status in $file" >&2
                ((failures++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ || "$amount" =~ ^0+$ ]]; then
                echo "[FAIL] Invalid amount in $file" >&2
                ((failures++))
            fi

        done < "$file"
    done
}

# Phase 5 - Functional Test
check_functional_test() {
    local expected="tests/expected_output.txt"

    if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) "$expected"; then
        echo "[FAIL] Functional test failed" >&2
        ((failures++))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
