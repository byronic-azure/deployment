#!/usr/bin/env bash
# Per-boot reconciliation. The Docker daemon itself runs as the "dockerd"
# terminal (see run-dockerd.sh); this script ensures custom bridge egress is
# allowed, waits for the daemon socket, and makes it usable without sudo. It is
# idempotent and returns. As a fallback (e.g. if the terminal did not launch),
# it will start dockerd in the background itself.
set -euo pipefail

# Reset the stale legacy FORWARD DROP policy so Compose custom bridge networks
# have outbound connectivity (mirrors run-dockerd.sh; harmless if already set).
sudo iptables-legacy -P FORWARD ACCEPT 2>/dev/null || true

# Give the dockerd terminal a chance to bring the daemon up.
for _ in $(seq 1 15); do
  if sudo docker info >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

# Fallback: start dockerd here if the terminal did not (idempotent).
if ! sudo docker info >/dev/null 2>&1; then
  sudo rm -f /var/run/docker.pid
  sudo nohup dockerd >/tmp/dockerd.log 2>&1 &
  for _ in $(seq 1 30); do
    if sudo docker info >/dev/null 2>&1; then
      break
    fi
    sleep 1
  done
fi

if ! sudo docker info >/dev/null 2>&1; then
  echo "start.sh: dockerd did not become ready; see the dockerd terminal or /tmp/dockerd.log" >&2
  exit 1
fi

# Allow the agent user to use the Docker socket without sudo in this session.
sudo chmod 666 /var/run/docker.sock 2>/dev/null || true

echo "start.sh: Docker daemon ready ($(docker --version))."
