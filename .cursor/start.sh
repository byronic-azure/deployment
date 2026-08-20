#!/usr/bin/env bash
# Per-boot runtime setup: start the Docker daemon inside the Cloud Agent VM and
# make custom bridge networks reachable. Must be idempotent and must return.
set -euo pipefail

# The base VM ships an iptables-legacy FORWARD policy of DROP and only
# masquerades the default docker0 subnet. Docker writes its real rules into the
# nftables tables, so without this, containers on Compose-defined bridge
# networks (e.g. blast-net) have no outbound connectivity. Reset the stale
# legacy FORWARD policy so forwarded packets from custom bridges are allowed.
sudo iptables-legacy -P FORWARD ACCEPT 2>/dev/null || true

# Start dockerd if it is not already running (idempotent across restarts).
if ! sudo docker info >/dev/null 2>&1; then
  sudo rm -f /var/run/docker.pid
  sudo nohup dockerd >/tmp/dockerd.log 2>&1 &
fi

# Wait for the daemon socket to become responsive.
for i in $(seq 1 30); do
  if sudo docker info >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

if ! sudo docker info >/dev/null 2>&1; then
  echo "start.sh: dockerd failed to become ready; see /tmp/dockerd.log" >&2
  tail -n 20 /tmp/dockerd.log >&2 || true
  exit 1
fi

# Let the agent user reach the socket without sudo in this session.
sudo chmod 666 /var/run/docker.sock || true

echo "start.sh: Docker daemon ready ($(docker --version))."
