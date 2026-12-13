#!/usr/bin/env bash
# Idempotent ufw baseline: Tailscale everywhere, plus public 22/80/443 on prod only;
# hlab is tailnet-only. Deny everything else. Run on the VM itself (via
# `make ufw-apply`, which passes ENV) after `tailscale up` has created tailscale0 - the
# "allow in on tailscale0" rule needs it to exist.
# Usage: setup-ufw.sh hlab|prod

set -euo pipefail

HOST_ENV="${1:-}"
case "$HOST_ENV" in
    hlab|prod) ;;
    *) echo "Usage: $0 hlab|prod" >&2; exit 1 ;;
esac

if ! command -v ufw >/dev/null 2>&1; then
    echo "INFO: ufw not found, installing..."
    sudo apt-get update && sudo apt-get install -y ufw
fi

if ! ip link show tailscale0 >/dev/null 2>&1; then
    echo "ERROR: tailscale0 interface not found. Run 'sudo tailscale up' first." >&2
    exit 1
fi

echo "INFO: Applying ufw baseline..."
sudo ufw default deny incoming
sudo ufw default allow outgoing

if [ "$HOST_ENV" = prod ]; then
    sudo ufw allow 22/tcp comment 'SSH'
    sudo ufw allow 80/tcp comment 'nginx HTTP'
    sudo ufw allow 443/tcp comment 'nginx HTTPS'
else
    # Tailnet-only: drop any public allows left over from earlier runs.
    for rule in 22/tcp 80/tcp 443/tcp; do
        sudo ufw delete allow "$rule" >/dev/null 2>&1 || true
    done
fi
sudo ufw allow 41641/udp comment 'tailscale direct connections'
sudo ufw allow in on tailscale0 comment 'trust all traffic from the tailnet'

sudo ufw --force enable
sudo ufw status verbose
