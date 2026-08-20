#!/usr/bin/env bash
# Idempotent environment bootstrap for the Blast node deployment repo.
# Installs Docker Engine + the Compose plugin and configures the daemon so it
# runs inside the Cloud Agent VM (nested containers). Per-boot runtime setup
# (starting dockerd, firewall reconciliation) lives in start.sh instead.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

# Finish any interrupted dpkg configuration, keeping existing conffiles.
sudo dpkg --configure -a --force-confold >/dev/null 2>&1 || true

# Base packages needed for the Docker apt repo and nested-container storage.
sudo apt-get update -qq
sudo apt-get install -y -o Dpkg::Options::=--force-confold \
  ca-certificates curl gnupg fuse-overlayfs uidmap iptables >/dev/null

# Docker's official apt repository (idempotent).
sudo install -m 0755 -d /etc/apt/keyrings
if [ ! -f /etc/apt/keyrings/docker.gpg ]; then
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
fi
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

sudo apt-get update -qq
sudo apt-get install -y -o Dpkg::Options::=--force-confold \
  docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin >/dev/null

# The default overlayfs/overlay2 storage driver cannot mount inside this nested
# VM ("invalid argument"). fuse-overlayfs works; disable the containerd
# snapshotter so the classic fuse-overlayfs graphdriver is used.
sudo mkdir -p /etc/docker
echo '{
  "storage-driver": "fuse-overlayfs",
  "features": { "containerd-snapshotter": false }
}' | sudo tee /etc/docker/daemon.json >/dev/null

# Allow the agent user to use the Docker socket without sudo.
sudo groupadd -f docker
sudo usermod -aG docker "$(id -un)" || true

echo "install.sh: Docker $(docker --version 2>/dev/null || echo 'not found') ready."
