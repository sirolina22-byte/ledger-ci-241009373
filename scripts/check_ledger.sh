#!/bin/bash
failures=0

check_structure() {
  local dir
  for dir in batches scripts tests/sample_batches
  do
    if [[ ! -d "$dir" ]]; then
      echo "[FAIL] missing directory: $dir" >&2
      failures=$((failures + 1))
    fi
  done
  if [[ ! -f tests/expected_output.txt ]]; then
    echo "[FAIL] missing file: tests/expected_output.txt" >&2
    failures=$((failures + 1))
  fi
}

check_scripts() {
  local script first_line
  for script in scripts/*.sh
  do
    first_line=$(head -n 1 "$script")
    if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
      echo "[FAIL] bad shebang: $script" >&2
      failures=$((failures + 1))
    fi
    if [[ ! -x "$script" ]]; then
      echo "[FAIL] not executable: $script" >&2
      failures=$((failures + 1))
    fi
    if ! bash -n "$script"; then
      echo "[FAIL] syntax error: $script" >&2
      failures=$((failures + 1))
    fi
  done
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/
  then
    echo "[FAIL] secret-like value found" >&2
    failures=$((failures + 1))
  fi
}

check_batches() {
  local file tx_id category status amount extra
  for file in batches/*.csv
  do
    if [[ ! -s "$file" ]]; then
      echo "[FAIL] empty file: $file" >&2
      failures=$((failures + 1))
      continue
    fi
    while IFS=, read -r tx_id category status amount extra
    do
      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        echo "[FAIL] bad column count: $file -> $tx_id" >&2
        failures=$((failures + 1))
        continue
      fi
      if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        echo "[FAIL] bad status: $tx_id" >&2
        failures=$((failures + 1))
      fi
      if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
        echo "[FAIL] bad amount: $tx_id" >&2
        failures=$((failures + 1))
      fi
    done < "$file"
  done
}

check_functional_test() {
  if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt
  then
    echo "[FAIL] report does not match expected output" >&2
    failures=$((failures + 1))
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

