#!/usr/bin/env bash
# ex5_passwd_fields.sh
# Description:
#   Save the 1st and 3rd fields of /etc/passwd into a dated file (YYYY-MM-DD),
#   and prune old snapshots so that we don't keep them for more than N days.
# Usage:
#   ex5_passwd_fields.sh [--outdir DIR] [--keep-days N]
# Options:
#   --outdir DIR     Output directory (default: "$HOME/passwd-daily")
#   --keep-days N    Keep at most N days of files (default: 2)
# Exit codes:
#   0=OK, 1=usage error, 2=runtime error
set -euo pipefail

usage() {
  cat <<'EOF'
ex5_passwd_fields.sh - dump 1st and 3rd fields from /etc/passwd daily.

Examples:
  ex5_passwd_fields.sh
  ex5_passwd_fields.sh --outdir "$HOME/custom" --keep-days 3
EOF
}

OUTDIR="${HOME}/passwd-daily"
KEEP_DAYS=2

while [[ $# -gt 0 ]]; do
  case "$1" in
    --outdir)   OUTDIR="${2:-}"; shift 2 ;;
    --keep-days) KEEP_DAYS="${2:-}"; shift 2 ;;
    -h|--help)  usage; exit 0 ;;
    *) echo "Unknown arg: $1" >&2; usage; exit 1 ;;
  esac
done

# Validate KEEP_DAYS
if ! [[ "${KEEP_DAYS}" =~ ^[0-9]+$ ]] || [[ "${KEEP_DAYS}" -lt 1 ]]; then
  echo "ERROR: --keep-days must be a positive integer." >&2
  exit 1
fi

mkdir -p "${OUTDIR}"

# Create a temp file and move atomically to avoid partial writes
TODAY="$(date +%F)"  # YYYY-MM-DD
OUTFILE="${OUTDIR}/passwd_${TODAY}.txt"
TMPFILE="$(mktemp "${OUTFILE}.XXXX.tmp")"

# Extract fields: 1=username, 3=UID, delimiter is ':'
# Use LC_ALL=C to avoid locale surprises.
LC_ALL=C cut -d: -f1,3 /etc/passwd > "${TMPFILE}"

# Atomically place the final file (overwrite today's if already present)
mv -f "${TMPFILE}" "${OUTFILE}"

# Prune older files: keep at most KEEP_DAYS days (delete older than KEEP_DAYS-1)
# `-mtime +X` means strictly greater than X days old.
THRESHOLD=$((KEEP_DAYS - 1))
find "${OUTDIR}" -type f -name 'passwd_*.txt' -mtime +"${THRESHOLD}" -print -delete >/dev/null 2>&1 || true

echo "Wrote: ${OUTFILE}"

