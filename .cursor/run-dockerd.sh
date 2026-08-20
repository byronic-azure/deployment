#!/usr/bin/env bash
# Long-running foreground Docker daemon, launched as a Cloud Agent terminal so
# its lifecycle and logs stay visible. Runs on every boot.
set -euo pipefail

# The base VM ships an iptables-legacy FORWARD policy of DROP and only
# masquerades the default docker0 subnet, while Docker writes its real rules to
# the nftables tables. Without resetting this, containers on Compose-defined
# custom bridge networks (e.g. blast-net) have no outbound connectivity.
sudo iptables-legacy -P FORWARD ACCEPT 2>/dev/null || true

# Clear any stale pidfiles from a previous boot so dockerd starts cleanly.
sudo rm -f /var/run/docker.pid 2>/dev/null || true

exec sudo dockerd
