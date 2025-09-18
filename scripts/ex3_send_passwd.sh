#!/usr/bin/env bash
# ex3_send_passwd.sh
# Description:
#   Ping/check SSH to a remote host and copy a source file (default: /etc/passwd)
#   into a destination directory in the remote user's home.
#
# Usage:
#   ./ex3_send_passwd.sh USER HOST
#   ./ex3_send_passwd.sh USER HOST --file /tmp/fake_passwd --dest-dir /tmp --port 2222
#   ./ex3_send_passwd.sh USER HOST --password 'plain' --port 2222    # insecure, see notes
#
# Notes:
#   - SSH key authentication is strongly recommended (use ssh-copy-id).
#   - Password mode requires sshpass; passing password on CLI is insecure.
#   - Use --dry-run to see the actions without performing them.
#
# Exit codes:
#   0 = OK (copied)
#   1 = usage / missing parameters
#   2 = missing command (ping/ssh/scp/sshpass)
#   3 = host unreachable / ssh failed
#   4 = scp failed
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Usage:
  ex3_send_passwd.sh USER HOST [options]

Options:
  --file PATH         Source file to copy (default /etc/passwd)
  --dest-dir PATH     Destination directory under remote user's home (default: ~/)
  --port N            SSH port (default 22)
  --password PASS     Use password auth (requires sshpass). Passing password on CLI is insecure.
  --ssh-opts OPTS     Extra options to pass to ssh/scp (quoted)
  --dry-run           Print actions but don't perform copy
  -h, --help          Show this help
USAGE
}

err() { printf 'Error: %s\n' "$*" >&2; }
require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    err "Missing required command: $1"
    exit 2
  fi
}

# Default values
src_file="/etc/passwd"
dest_dir="~"
port=22
password=""
ssh_opts=""
dry_run=false

# Parse positional + flags
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then usage; exit 0; fi
if [[ $# -lt 2 ]]; then usage; exit 1; fi

user="$1"; shift
host="$1"; shift

while [[ $# -gt 0 ]]; do
  case "$1" in
    --file) shift; src_file="${1:-}"; shift ;;
    --dest-dir) shift; dest_dir="${1:-}"; shift ;;
    --port) shift; port="${1:-}"; shift ;;
    --password) shift; password="${1:-}"; shift ;;
    --ssh-opts) shift; ssh_opts="${1:-}"; shift ;;
    --dry-run) dry_run=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $1"; usage; exit 1 ;;
  esac
done

# Basic requirements
require_cmd ssh
require_cmd scp

# If user requested password mode, require sshpass
if [[ -n "$password" ]]; then
  if ! command -v sshpass >/dev/null 2>&1; then
    err "sshpass is required for --password mode but not installed."
    exit 2
  fi
fi

# Validate src file existence locally
if [[ ! -f "$src_file" ]]; then
  err "Source file does not exist: $src_file"
  exit 1
fi

# Prefer checking SSH reachability (not only ping)
ssh_check_cmd=(ssh -p "$port")
# Append user@host and batch options
ssh_check_cmd+=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no "$user@$host" "echo OK" 2>/dev/null)

if "$dry_run"; then
  printf 'DRY-RUN: Would check SSH connectivity: %s\n' "${ssh_check_cmd[*]}"
else
  printf 'Checking SSH connectivity to %s@%s:%s ...\n' "$user" "$host" "$port"
  if ! "${ssh_check_cmd[@]}" >/dev/null 2>&1; then
    # If BatchMode (key-only) failed but password available, try password-mode check
    if [[ -n "$password" ]]; then
      # Attempt a password-based ssh test; use sshpass -f to reduce ps exposure
      pwfile="$(mktemp)"
      printf '%s' "$password" > "$pwfile"
      sshpass -f "$pwfile" ssh -p "$port" -o ConnectTimeout=5 -o StrictHostKeyChecking=no "$user@$host" "echo OK" >/dev/null 2>&1 || true
      rm -f "$pwfile"
      # re-check exit status properly by rerunning in a subshell capture
      if ! sshpass -p "$password" ssh -p "$port" -o ConnectTimeout=5 -o StrictHostKeyChecking=no "$user@$host" "echo OK" >/dev/null 2>&1; then
        err "SSH authentication to $user@$host failed (key and password attempts failed)."
        exit 3
      fi
    else
      err "SSH authentication to $user@$host failed (no password mode)."
      exit 3
    fi
  fi
fi

# Compose remote destination dir (resolve tilde safely on remote via quotes)
remote_dir="$dest_dir"
remote_timestamp="$(date +%Y%m%d-%H%M%S)"
remote_basename="$(basename "$src_file")"
remote_filename="${remote_basename}.from_$(hostname -s)_${remote_timestamp}"

# Build ssh/scp options arrays
ssh_common_opts=( -p "$port" -o StrictHostKeyChecking=no )
if [[ -n "$ssh_opts" ]]; then
  # split ssh_opts string into array words (basic)
  # shellcheck disable=SC2206
  ssh_common_opts+=( ${ssh_opts} )
fi

scp_cmd=(scp -P "$port")
if [[ -n "$ssh_opts" ]]; then
  # pass extra options via -o for scp if provided as -oX=Y style in ssh_opts string
  # otherwise rely on default options above
  # nothing special here; user-supplied ssh_opts already appended to ssh_common_opts
  :
fi

# Prepare remote target path and create remote dir
mkdir_remote_cmd=(ssh "${ssh_common_opts[@]}" "$user@$host" "mkdir -p '$remote_dir' && printf '%s' '$remote_dir'")

if "$dry_run"; then
  printf 'DRY-RUN: Would create remote dir: %s@%s:%s\n' "$user" "$host" "$remote_dir"
  printf 'DRY-RUN: Would copy %s -> %s@%s:%s/%s\n' "$src_file" "$user" "$host" "$remote_dir" "$remote_filename"
  exit 0
fi

# Create remote directory (and confirm)
if ! "${mkdir_remote_cmd[@]}" >/dev/null 2>&1; then
  err "Failed to create remote directory on ${user}@${host}:${remote_dir}"
  exit 3
fi

# Use sshpass -f method to avoid exposing password in process list where possible
if [[ -n "$password" ]]; then
  pwfile="$(mktemp)"
  printf '%s' "$password" > "$pwfile"
  # use scp via sshpass -f
  if ! sshpass -f "$pwfile" scp -o StrictHostKeyChecking=no -P "$port" "$src_file" "${user}@${host}:${remote_dir}/${remote_filename}"; then
    rm -f "$pwfile"
    err "scp failed (password mode)"
    exit 4
  fi
  rm -f "$pwfile"
else
  if ! scp -o StrictHostKeyChecking=no -P "$port" "$src_file" "${user}@${host}:${remote_dir}/${remote_filename}"; then
    err "scp failed"
    exit 4
  fi
fi

printf 'File copied to %s@%s:%s/%s\n' "$user" "$host" "$remote_dir" "$remote_filename"
exit 0

