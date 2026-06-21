#!/bin/bash
# Verify the reverse tunnel launchd service and end-to-end connectivity.
# Requires root to read the tunnel key and query the system launchd domain.
set -euo pipefail

[[ $EUID -ne 0 ]] && exec sudo "$0" "$@"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

DAEMON_LABEL="com.user.reversetunnel.$TUNNEL_NAME"
SYSTEM_KEY="/etc/ssh/reverse-tunnel-$TUNNEL_NAME"
LOCAL_KEY="$SCRIPT_DIR/$TUNNEL_KEY"
PASS=0
FAIL=0

ok()   { echo "  [OK]  $*"; PASS=$((PASS+1)); }
fail() { echo "  [FAIL] $*"; FAIL=$((FAIL+1)); }
info() { echo "  [--]  $*"; }

echo "=== Reverse tunnel verify: $TUNNEL_NAME ==="
echo

# 1. Launchd daemon registered
# `launchctl list` (no label) gives three tab-separated columns: PID  ExitStatus  Label
echo "1. launchd daemon"
entry=$(launchctl list | grep -F "$DAEMON_LABEL" || true)
if [[ -z "$entry" ]]; then
    fail "daemon '$DAEMON_LABEL' not found — run configure-mac.sh"
else
    pid=$(echo "$entry" | awk '{print $1}')
    last_exit=$(echo "$entry" | awk '{print $2}')
    if [[ "$pid" =~ ^[0-9]+$ ]]; then
        ok "daemon running (PID $pid)"
    else
        fail "daemon registered but not running (last exit code: $last_exit)"
        info "check logs: /tmp/reversetunnel-$TUNNEL_NAME.log / .err"
    fi
fi

echo

# 2. SSH tunnel process alive
echo "2. SSH tunnel process"
if pgrep -f "ssh.*$SERVER_IP" &>/dev/null; then
    ok "ssh process found"
else
    fail "no ssh process to $SERVER_IP"
fi

echo

# 3. SSH banner on tunnel port — confirms it's sshd (not just any open port)
# Can't run remote commands: the tunnel user has no login shell.
echo "3. SSH banner on $SERVER_IP:$TUNNEL_PORT"
banner=$(echo "" | nc -w 3 "$SERVER_IP" "$TUNNEL_PORT" 2>/dev/null | head -1 || true)
if echo "$banner" | grep -qi "^SSH-"; then
    ok "SSH banner received: $banner"
else
    fail "no SSH banner on port $TUNNEL_PORT (got: ${banner:-<nothing>})"
fi

echo

# 4. End-to-end TCP probe through the tunnel
echo "4. End-to-end TCP probe"
if nc -z -w 5 "$SERVER_IP" "$TUNNEL_PORT" &>/dev/null 2>&1; then
    ok "TCP connection to $SERVER_IP:$TUNNEL_PORT succeeded"
else
    fail "cannot reach $SERVER_IP:$TUNNEL_PORT"
fi

echo
echo "=== Results: $PASS passed, $FAIL failed ==="

[[ $FAIL -eq 0 ]]
