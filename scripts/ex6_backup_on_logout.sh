#!/usr/bin/env bash
# ex6_backup_on_logout.sh
# Description:
#   Create a compressed backup of the current user's HOME on logout.
#   Intended to be invoked from ~/.bash_logout (per-user) or /etc/bash.bash_logout (system-wide).
# Usage:
#   ex6_backup_on_logout.sh [--dest DIR] [--prefix NAME] [--exclude PATTERN ...]
# Options:
#   --dest DIR       Destination directory for backups (default: "$HOME/home-backups")
#   --prefix NAME    Archive prefix (default: "$USER-home")
#   --exclude PATT   Extra tar exclude patterns (repeatable)
# Notes:
#   - The script excludes common caches by default.
#   - The destination dir is excluded automatically to avoid recursion.
# Exit codes:
#   0=OK, 1=usage error, 2=runtime error
set -euo pipefail

usage() {
  cat <<'EOF'
ex6_backup_on_logout.sh - backup your home directory on logout.

Example (add to ~/.bash_logout):
  [ -x "$HOME/scripts/ex6_backup_on_logout.sh" ] && "$HOME/scripts/ex6_backup_on_logout.sh" --dest "$HOME/home-backups"
EOF
}

DEST="${HOME}/home-backups"
PREFIX="${USER}-home"
EXTRA_EXCLUDES=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dest)   DEST="${2:-}"; shift 2 ;;
    --prefix) PREFIX="${2:-}"; shift 2 ;;
    --exclude) EXTRA_EXCLUDES+=("--exclude=${2:-}"); shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown arg: $1" >&2; usage; exit 1 ;;
  esac
done

mkdir -p "${DEST}"

TS="$(date +%Y%m%d-%H%M%S)"
ARCHIVE="${DEST}/${PREFIX}-${TS}.tar.gz"

# Build exclude list
EXCLUDES=(
  "--exclude=${DEST##${HOME}/*}"        # exclude DEST if inside HOME
  --exclude=.cache
  --exclude=.local/share/Trash
  --exclude=**/*.tmp
  --exclude=**/~*
  --exclude=**/*.swp
)
# If DEST is absolute under HOME, resolve relative exclude correctly
if [[ "${DEST}" == "${HOME}"* ]]; then
  EXCLUDES=( "--exclude=$(realpath --relative-to="${HOME}" "${DEST}")" "${EXCLUDES[@]:1}" )
fi
EXCLUDES+=( "${EXTRA_EXCLUDES[@]}" )

# Create archive from HOME's parent to preserve base name cleanly
tar -C "$(dirname "${HOME}")" -czf "${ARCHIVE}" "${EXCLUDES[@]}" "$(basename "${HOME}")"

echo "Backup created: ${ARCHIVE}"

