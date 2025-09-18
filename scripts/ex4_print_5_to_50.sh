#!/usr/bin/env bash
# ex4_print_5_to_50.sh
# Description:
#   Print numbers from start to end (inclusive), one per line.
#   Defaults: start=5 end=50 step=1
# Usage:
#   ./ex4_print_5_to_50.sh                      # prints 5..50
#   ./ex4_print_5_to_50.sh --start 3 --end 20 --step 2
#   ./ex4_print_5_to_50.sh 10 20                # prints 10..20
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Usage:
  ./ex4_print_5_to_50.sh                 # prints 5..50
  ./ex4_print_5_to_50.sh --start 3 --end 20 --step 2
  ./ex4_print_5_to_50.sh 10 20           # prints 10..20
Options:
  --start N    Starting integer (default 5)
  --end N      Ending integer (default 50)
  --step N     Step integer (default 1). Can be negative if start > end.
  -h, --help   Show this help
USAGE
}

die() { echo "Error: $*" >&2; exit 1; }
is_int() { [[ "${1:-}" =~ ^-?[0-9]+$ ]]; }

main() {
  # defaults
  local start=5 end=50 step=1

  # quick help
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then usage; exit 0; fi

  # parse options / positionals
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --start)
        shift
        [[ $# -gt 0 ]] || die "--start requires a value"
        start="${1}"
        ;;
      --end)
        shift
        [[ $# -gt 0 ]] || die "--end requires a value"
        end="${1}"
        ;;
      --step)
        shift
        [[ $# -gt 0 ]] || die "--step requires a value"
        step="${1}"
        ;;
      -h|--help)
        usage; exit 0
        ;;
      *)
        # Positional pair: <start> <end>
        if [[ $# -eq 2 ]]; then
          start="$1"
          end="$2"
          break
        else
          echo "Unknown argument: $1" >&2
          usage
          exit 1
        fi
        ;;
    esac
    shift || true
  done

  # validate integers
  for vname in start end step; do
    # shellcheck disable=SC2154
    local val="${!vname}"
    is_int "$val" || die "$vname must be an integer (got: $val)"
  done

  # step can't be zero
  [[ "$step" -ne 0 ]] || die "step must not be zero"

  # decide direction and loop
  if (( step > 0 )); then
    if (( start > end )); then
      # Nothing to print with positive step when start > end; not an error.
      exit 0
    fi
    for (( i = start; i <= end; i += step )); do
      printf '%d\n' "$i"
    done
  else
    if (( start < end )); then
      # Nothing to print with negative step when start < end; not an error.
      exit 0
    fi
    for (( i = start; i >= end; i += step )); do
      printf '%d\n' "$i"
    done
  fi
}

main "$@"

