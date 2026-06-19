#!/usr/bin/env python3
"""Generate a LaunchDaemon plist for the reverse SSH tunnel."""

import argparse
import plistlib
import sys

parser = argparse.ArgumentParser()
parser.add_argument("--name",     required=True, help="Unique tunnel name (used in daemon label and log filenames)")
parser.add_argument("--key",      required=True, help="Absolute path to the SSH private key")
parser.add_argument("--user",     required=True, help="Tunnel user on the hop server")
parser.add_argument("--server",   required=True, help="Hop server IP or hostname")
parser.add_argument("--port",     required=True, help="Port to forward on the hop server")
parser.add_argument("--out",      required=True, help="Output plist file path")
args = parser.parse_args()

plist = {
    "Label": f"com.user.reversetunnel.{args.name}",
    "ProgramArguments": [
        "/usr/bin/ssh",
        "-N",
        "-R", f"0.0.0.0:{args.port}:localhost:22",
        "-i", args.key,
        "-o", "ServerAliveInterval=30",
        "-o", "ServerAliveCountMax=3",
        "-o", "ExitOnForwardFailure=yes",
        "-o", "StrictHostKeyChecking=accept-new",
        f"{args.user}@{args.server}",
    ],
    "RunAtLoad": True,
    "KeepAlive": True,
    "ThrottleInterval": 30,
    "StandardOutPath": f"/tmp/reversetunnel-{args.name}.log",
    "StandardErrorPath": f"/tmp/reversetunnel-{args.name}.err",
}

with open(args.out, "wb") as f:
    plistlib.dump(plist, f)

print(f"Written: {args.out}")
