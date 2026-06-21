#!/bin/bash
# Run on the Mac — configures power management, remote login, tunnel key, and launchd daemon
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

TUNNEL_NAME="default"
TUNNEL_USER="tunnel"
TUNNEL_PORT="2222"
TUNNEL_KEY="tunnel_key"
[[ -f "$SCRIPT_DIR/config.sh" ]] && source "$SCRIPT_DIR/config.sh"
[[ -z "$SERVER_IP" ]] && read -rp "Enter hop server IP: " SERVER_IP

KEY="$SCRIPT_DIR/$TUNNEL_KEY"
SYSTEM_KEY="/etc/ssh/reverse-tunnel-$TUNNEL_NAME"
PLIST_DEST="/Library/LaunchDaemons/com.user.reversetunnel.$TUNNEL_NAME.plist"

# --- Prevent sleep (on AC power) ---
# -c = AC power only; persists across reboots
sudo pmset -c sleep 0 hibernatemode 0 disksleep 0
echo "Sleep disabled on AC power."

# --- Enable Remote Login (sshd) ---

sudo systemsetup -setremotelogin on
echo "Remote Login enabled."

# --- Generate key if missing ---

if [[ ! -f "$KEY" ]]; then
    ssh-keygen -t ed25519 -f "$KEY" -N "" -C "reverse-tunnel"
    echo "Generated new key pair at $KEY"
fi

# --- Push public key to hop server ---

scp -q "$KEY.pub" "root@$SERVER_IP:/tmp/tunnel_pub_key"
ssh root@$SERVER_IP bash -s "$TUNNEL_USER" << 'REMOTE'
TUNNEL_USER="$1"
AUTH_KEYS="/home/$TUNNEL_USER/.ssh/authorized_keys"
KEY_BODY=$(awk '{print $2}' /tmp/tunnel_pub_key)
if grep -qF "$KEY_BODY" "$AUTH_KEYS" 2>/dev/null; then
    echo "SSH key already present, skipping."
else
    { printf 'no-pty,no-X11-forwarding,no-agent-forwarding,no-user-rc,permitopen="localhost:22" '; cat /tmp/tunnel_pub_key; } >> "$AUTH_KEYS"
    chmod 600 "$AUTH_KEYS"
    chown "$TUNNEL_USER:$TUNNEL_USER" "$AUTH_KEYS"
    echo "SSH key added."
fi
rm /tmp/tunnel_pub_key
REMOTE

# --- Copy key to system path (accessible before login, works with FileVault) ---

sudo install -m 600 -o root -g wheel "$KEY" "$SYSTEM_KEY"
echo "Key installed to $SYSTEM_KEY"

# --- Install launchd daemon ---

python3 "$SCRIPT_DIR/generate-plist.py" \
    --name "$TUNNEL_NAME" --key "$SYSTEM_KEY" --user "$TUNNEL_USER" \
    --server "$SERVER_IP" --port "$TUNNEL_PORT" \
    --out "/tmp/reversetunnel-$TUNNEL_NAME.plist"
sudo mv "/tmp/reversetunnel-$TUNNEL_NAME.plist" "$PLIST_DEST"
sudo chown root:wheel "$PLIST_DEST"
sudo chmod 644 "$PLIST_DEST"
sudo launchctl bootout system "$PLIST_DEST" 2>/dev/null || true
sudo launchctl bootstrap system "$PLIST_DEST"
echo "Tunnel daemon installed and started."
echo "Logs: /tmp/reversetunnel-$TUNNEL_NAME.{log,err}"

# --- Verify ---

echo ""
echo "Waiting for tunnel to connect..."
sleep 3
ssh root@$SERVER_IP "ss -tlnp | grep $TUNNEL_PORT" || echo "(tunnel did not connect)"
