#!/bin/bash
# Run on the SERVER (the machine with the static IP)
# Usage: sudo bash configure-static-hop.sh
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# --- Load config ---

TUNNEL_USER="tunnel"
TUNNEL_PORT="2222"
TUNNEL_KEY="tunnel_key"
if [[ -f "$SCRIPT_DIR/config.sh" ]]; then
    source "$SCRIPT_DIR/config.sh"
fi

SSHD_CONFIG=/etc/ssh/sshd_config

# --- Create tunnel user ---

if id "$TUNNEL_USER" &>/dev/null; then
    echo "User '$TUNNEL_USER' already exists, skipping creation."
else
    useradd -m -s /usr/sbin/nologin "$TUNNEL_USER"
    echo "User '$TUNNEL_USER' created."
fi

mkdir -p /home/$TUNNEL_USER/.ssh
chmod 700 /home/$TUNNEL_USER/.ssh
chown -R $TUNNEL_USER:$TUNNEL_USER /home/$TUNNEL_USER/.ssh

# --- Configure sshd ---

MATCH_BLOCK="Match User $TUNNEL_USER
    AllowTcpForwarding yes
    X11Forwarding no
    PermitTTY no
    ForceCommand /bin/false
    GatewayPorts clientspecified"

if grep -qF "GatewayPorts clientspecified" "$SSHD_CONFIG"; then
    echo "sshd_config already correct, skipping."
else
    python3 - "$SSHD_CONFIG" "$TUNNEL_USER" <<'EOF'
import sys, re
path, user = sys.argv[1], sys.argv[2]
with open(path) as f:
    content = f.read()
content = re.sub(r'\nMatch User ' + re.escape(user) + r'\b.*?(?=\nMatch |\Z)', '', content, flags=re.DOTALL)
with open(path, 'w') as f:
    f.write(content)
EOF
    printf '\n%s\n' "$MATCH_BLOCK" >> "$SSHD_CONFIG"
    echo "Applied Match User $TUNNEL_USER block to $SSHD_CONFIG"
fi

sshd -t && echo "Config syntax OK" || { echo "Config syntax error!"; exit 1; }
systemctl restart sshd
echo "sshd restarted."
