#!/bin/bash
# Run on the Mac — pushes configure-static-hop.sh to the hop server and executes it
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

TUNNEL_USER="tunnel"
TUNNEL_PORT="2222"
TUNNEL_KEY="tunnel_key"
if [[ -f "$SCRIPT_DIR/config.sh" ]]; then
    source "$SCRIPT_DIR/config.sh"
fi
if [[ -z "$SERVER_IP" ]]; then
    read -rp "Enter hop server IP: " SERVER_IP
fi

scp "$SCRIPT_DIR/configure-static-hop.sh" "$SCRIPT_DIR/config.sh" root@$SERVER_IP:/tmp/
ssh root@$SERVER_IP "bash /tmp/configure-static-hop.sh; rm /tmp/configure-static-hop.sh /tmp/config.sh"
