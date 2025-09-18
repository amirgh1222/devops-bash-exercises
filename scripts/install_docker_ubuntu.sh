#!/usr/bin/env bash
# install_docker_noble.sh
# Try to install Docker using codename "noble" (Ubuntu 24.04).
# If packages are unavailable for noble, automatically fallback to "jammy".
# Usage: sudo ./install_docker_noble.sh

set -Eeuo pipefail

# Ensure required commands exist
for cmd in curl gpg apt-get dpkg lsb_release file; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Required command missing: $cmd. Please install it and re-run."; exit 1; }
done

# Basic distro info
. /etc/os-release
DISTRO="${ID:-ubuntu}"
# force noble as requested
CODENAME="noble"
ARCH=$(dpkg --print-architecture || echo "amd64")

echo "Installing Docker repo for ${DISTRO}/${CODENAME} (arch=${ARCH})"

sudo mkdir -p /etc/apt/keyrings

KEY_URL="https://download.docker.com/linux/${DISTRO}/gpg"
TMP_KEY="/tmp/docker_gpg.raw"

echo "Downloading Docker GPG key from: $KEY_URL"
if ! curl -fsSL "$KEY_URL" -o "$TMP_KEY"; then
  echo "Warning: failed to download GPG key (network or remote). Aborting."
  exit 1
fi

# Sanity check: if content looks like HTML/text then abort
if file "$TMP_KEY" | grep -qi 'html\|text'; then
  echo "Warning: downloaded content appears to be HTML/text (not a key). Aborting."
  echo "Inspect /tmp/docker_gpg.raw for details."
  exit 1
fi

echo "Installing GPG key to /etc/apt/keyrings/docker.gpg"
sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg "$TMP_KEY"
sudo chmod a+r /etc/apt/keyrings/docker.gpg

# Add docker repo for noble
sudo tee /etc/apt/sources.list.d/docker.list > /dev/null <<'REPO'
deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/${DISTRO} noble stable
REPO

echo "Updating apt for codename 'noble'..."
if sudo apt-get update -o Acquire::AllowUnauthenticated=false; then
  echo "apt update succeeded for noble. Installing Docker packages..."
  if sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin; then
    echo "Docker installed for noble."
    sudo systemctl enable --now docker
    sudo docker run --rm hello-world || echo "Warning: 'hello-world' run failed — check docker service and logs."
    exit 0
  else
    echo "Install failed for noble despite apt update succeeding. Will fallback to 'jammy'."
  fi
else
  echo "apt update failed for noble. Will fallback to 'jammy'."
fi

# Fallback to jammy
echo "Switching repository to 'jammy' and retrying..."
sudo tee /etc/apt/sources.list.d/docker.list > /dev/null <<'REPO2'
deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/${DISTRO} jammy stable
REPO2

sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

echo "Enabling and starting docker service..."
sudo systemctl enable --now docker

echo "Test with: sudo docker run --rm hello-world"
if sudo docker run --rm hello-world; then
  echo "Docker installed and working (via jammy fallback)."
else
  echo "Final test failed. Check the docker service logs:"
  echo "  sudo journalctl -u docker --no-pager -n 50"
  exit 1
fi

