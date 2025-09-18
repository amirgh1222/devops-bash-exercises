#!/usr/bin/env bash
# ex7_ping_list.sh
# Description:
#   Read a list of destination IPs/hostnames (one per line), ping each one
#   sequentially, and save results to a daily log file named with the local hostname.
# Usage:
#   ex7_ping_list.sh --input FILE [--logdir DIR] [--count N] [--timeout SEC]
# Options:
#   --input FILE     Path to a file containing destinations (one per line)
#                    Lines starting with '#' or empty lines are ignored.
#   --logdir DIR     Directory for logs (default: "$HOME/ping-logs")
#   --count N        Ping count per host (default: 2)
#   --timeout SEC    Timeout per ping in seconds (default: 2)
# Exit codes:
#   0=OK, 1=usage error, 2=runtime error
set -euo pipefail

usage() {
  cat <<'EOF'
ex7_ping_list.sh - ping destinations from a file and log results.

Example:
  ex7_ping_list.sh --input ./targets.txt --logdir "$HOME/ping-logs" --count 2 --timeout 2
EOF
}

INPUT=""
LOGDIR="${HOME}/ping-logs"
COUNT=2
TIMEOUT=2

while [[ $# -gt 0 ]]; do
  case "$1" in
    --input)   INPUT="${2:-}"; shift 2 ;;
    --logdir)  LOGDIR="${2:-}"; shift 2 ;;
    --count)   COUNT="${2:-}"; shift 2 ;;
    --timeout) TIMEOUT="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown arg: $1" >&2; usage; exit 1 ;;
  esac
done

if [[ -z "${INPUT}" ]] || [[ ! -f "${INPUT}" ]]; then
  echo "ERROR: --input FILE is required and must exist." >&2
  usage; exit 1
fi

mkdir -p "${LOGDIR}"
HOST="$(hostname -s || hostname)"
TODAY="$(date +%F)"
LOGFILE="${LOGDIR}/ping_${HOST}_${TODAY}.log"

# Header (idempotent: only write if file is new/empty)
if [[ ! -s "${LOGFILE}" ]]; then
  {
    echo "# ping log for ${HOST} on ${TODAY}"
    echo "# format: ISO8601, destination, status, rtt_ms_or_dash"
  } >> "${LOGFILE}"
fi

while IFS= read -r dst; do
  # Skip blanks and comments
  [[ -z "${dst// }" || "${dst}" =~ ^[[:space:]]*# ]] && continue

  # Run ping (numeric output, no DNS timing)
  TS="$(date --iso-8601=seconds)"
  # Capture RTT if available (Linux ping prints 'time=XX ms' on success)
  if ping -n -c "${COUNT}" -W "${TIMEOUT}" "${dst}" >/tmp/ping.out 2>/tmp/ping.err; then
    rtt="$(awk -F'=' '/time=/{print $NF}' /tmp/ping.out | awk '{print $1}' | tail -n1)"
    rtt="${rtt:--}"
    echo "${TS}, ${dst}, UP, ${rtt}" >> "${LOGFILE}"
  else
    echo "${TS}, ${dst}, DOWN, -" >> "${LOGFILE}"
  fi
done < "${INPUT}"

echo "Wrote log: ${LOGFILE}"

