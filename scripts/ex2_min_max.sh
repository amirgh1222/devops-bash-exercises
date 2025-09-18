#!/usr/bin/env bash
# ex2_min_max.sh
# Reads N numbers (default 20) and prints min and max.
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Usage:
  ./ex2_min_max.sh               # Interactive mode (default 20 numbers)
  ./ex2_min_max.sh --count N     # Custom count
  ./ex2_min_max.sh 1 2 3 ...     # Numbers as arguments
  seq 1 20 | ./ex2_min_max.sh    # Read from stdin

Supports integers and floating-point numbers.
USAGE
}

is_number() {
  [[ "${1:-}" =~ ^[+-]?[0-9]+([.][0-9]+)?$ ]]
}

calc_min_max() {
  awk '
    BEGIN{ have=0 }
    /^[ \t]*[-+]?[0-9]+([.][0-9]+)?[ \t]*$/{
      n=$1
      if(!have){min=max=n; have=1}
      if(n<min){min=n}
      if(n>max){max=n}
      count++
      next
    }
    /^[ \t]*$/ { next }
    { bad=1 }
    END{
      if(bad){ exit 1 }
      if(!have){ exit 2 }
      printf("count=%d\nmin=%s\nmax=%s\n", count, min, max)
    }'
}

main() {
  local count=20
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then usage; exit 0; fi
  if [[ "${1:-}" == "--count" ]]; then
    shift
    count="${1:-}"
    if ! [[ "$count" =~ ^[0-9]+$ && "$count" -gt 0 ]]; then
      echo "Error: --count must be a positive integer." >&2; exit 1
    fi
    shift || true
  fi

  if [[ $# -gt 0 ]]; then
    for a in "$@"; do
      if ! is_number "$a"; then echo "Invalid number: $a" >&2; exit 1; fi
    done
    printf "%s\n" "$@" | calc_min_max
  elif ! tty -s; then
    calc_min_max
  else
    echo "Enter $count numbers:"
    nums=()
    while ((${#nums[@]}<count)); do
      read -rp "[$((${#nums[@]}+1))/$count] > " v
      if is_number "$v"; then nums+=("$v"); else echo "Not a number, try again."; fi
    done
    printf "%s\n" "${nums[@]}" | calc_min_max
  fi
}
main "$@"

