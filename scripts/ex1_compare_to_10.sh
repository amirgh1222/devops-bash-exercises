#!/usr/bin/env bash
# ex1_compare_to_10.sh
# Reads a number, compares it to 10, prints: larger | equal | smaller
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Usage:
  ./ex1_compare_to_10.sh [NUMBER]

If NUMBER is not provided, the script will ask interactively.
Both integers and floating-point numbers are accepted.
USAGE
}

is_number() {
  # Matches integers or floating-point numbers with optional sign
  [[ "${1:-}" =~ ^[+-]?[0-9]+([.][0-9]+)?$ ]]
}

compare() {
  local n="$1"
  # Use awk for reliable floating-point comparison
  awk -v n="$n" 'BEGIN {
    if (n > 10)      { print "larger" }
    else if (n == 10){ print "equal"  }
    else             { print "smaller"}
  }'
}

main() {
  local value="${1:-}"

  # Show help
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage; exit 0
  fi

  # Interactive input if no argument given
  if [[ -z "${value}" ]]; then
    read -rp "Enter a number: " value
  fi

  # Validate input
  if ! is_number "$value"; then
    echo "Error: input must be a number." >&2
    exit 1
  fi

  # Perform comparison
  compare "$value"
}

main "$@"

