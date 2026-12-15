#!/usr/bin/env python3
"""The admin switches itself to a configuration it has not run before, and runs it.

The inline realm config declares `admin`, and its nube puts the file `marker` beside the
realm config into /etc. This writes a value there that no earlier run used and switches
the admin alone. The value can only be in the running system afterwards if this switch
built a new configuration, on the admin and without qrexec, and activated it.

usage: admin_switches_itself.py <flake-ref>
"""
import os
import secrets
import socket
import subprocess
import sys
from pathlib import Path

LIVE = "/etc/qixos-test/admin-marker"


def main(argv):
    if len(argv) != 2:
        print(f"usage: {argv[0]} <flake-ref>", file=sys.stderr)
        return 2
    flake = argv[1]
    admin = socket.gethostname()
    marker = Path(flake.rsplit("#", 1)[0]) / "families" / admin / "marker"
    value = secrets.token_hex(8)
    failed = []

    committed = marker.read_text()
    marker.write_text(value + "\n")
    try:
        switch = subprocess.run(["qixos-rebuild", "--flake", flake, "switch", "--only", admin])
    finally:
        # The tree is the one the next push compares against.
        marker.write_text(committed)
    if switch.returncode != 0:
        failed.append(f"`qixos-rebuild switch --only {admin}` exited {switch.returncode}")

    try:
        live = Path(LIVE).read_text().strip()
    except OSError as e:
        live = f"unreadable: {e}"
    if live != value:
        failed.append(f"{LIVE} on {admin} is {live!r} and this run wrote {value!r}, so the running system is not the one this switch built")

    booted, running = os.path.realpath("/nix/var/nix/profiles/system"), os.path.realpath("/run/current-system")
    if booted != running:
        failed.append(f"{admin} runs {running} and would boot {booted}")

    for line in failed:
        print(line, file=sys.stderr)
    if not failed:
        print(f"{admin} built, activated and would boot the configuration with marker {value}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
