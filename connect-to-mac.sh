#!/bin/bash
# Connect to the Mac from an external machine via the hop server
source "$(dirname "$0")/config.sh" && ssh -p "$TUNNEL_PORT" "$SERVER_IP"
