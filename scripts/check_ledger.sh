#!/usr/bin/env bash

failures=0

check_structure() {
    echo "Checking project structure..."

    for dir in batches scripts tests/sample_batches; do
        if [[ -d "$dir" ]]; then
            echo "PASS: $dir exists"
        else
            echo "FAIL: $dir is missing"
            ((failures++))
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        echo "PASS: expected_output.txt exists"
    else
        echo "FAIL: expected_output.txt is missing"
        ((failures++))
    fi
}

check_scripts() {
    echo "Checking shell scripts..."

    for script in scripts/*.sh; do
        [[ -f "$script" ]] || continue

        if [[ "$(head -n 1 "$script")" == "#!/usr/bin/env bash" || "$(head -n 1 "$script")" == "#!/bin/bash" ]]; then
            echo "PASS: $script shebang"
        else
            echo "FAIL: $script shebang"
            ((failures++))
        fi

        if [[ -x "$script" ]]; then
            echo "PASS: $script is executable"
        else
            echo "FAIL: $script is not executable"
            ((failures++))
        fi

        if bash -n "$script"; then
            echo "PASS: $script syntax"
        else
            echo "FAIL: $script syntax"
            ((failures++))
        fi
    done
}

check_secrets() {
    echo "Checking for hardcoded secrets..."

    if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "FAIL: Potential secret found"
        ((failures++))
    else
        echo "PASS: No hardcoded secrets found"
    fi
}

check_batches() {
    echo "Checking CSV batches..."

    for file in batches/*.csv; do
        if [[ ! -s "$file" ]]; then
            echo "FAIL: $file is missing or empty"
            ((failures++))
            continue
        fi

        line_number=0

        while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id$category$status$amount$extra" ]]; do
            ((line_number++))

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "FAIL: Invalid columns in $file line $line_number"
                ((failures++))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "FAIL: Invalid status in $file line $line_number"
                ((failures++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "FAIL: Invalid amount in $file line $line_number"
                ((failures++))
            fi
        done < "$file"
    done
}

check_functional_test() {
    echo "Checking report output..."

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "PASS: Report matches expected output"
    else
        echo "FAIL: Report does not match expected output"
        ((failures++))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if [[ "$failures" -eq 0 ]]; then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!"
    exit 1
fi
