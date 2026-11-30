#!/usr/bin/env python3
"""qixos-rebuild relock re-locks a localFlake, from the admin through a disposable.

The fixture is a git repo made here on the admin, holding an outer config whose one nube
is a localFlake, and that flake on a stale lock. After a relock the flake holds a real
lock, fetched by a disposable the admin called itself.

It needs the README's qixos.LockFlakes line for the admin, and a qixos-rebuild with
`relock` on PATH (see QIXCORE in the README).

usage: admin_relocks_a_local_flake.py
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

from vault_relocks_live_flakes import FLAKE, STALE_LOCK, STALE_REV

OUTER = """{
  outputs = { ... }: {
    qixosConfigurations.local = {
      managementTag = "created-by-qixos-admin-test";
      baseTemplate = "qixos-admin-test-base-template";
      standaloneNubes.test-smoke-relock-local = {
        properties.label = "red";
        localFlake = { path = "nube"; output = "unused"; };
      };
    };
  };
}
"""


def main(argv):
    if len(argv) != 1:
        print(f"usage: {argv[0]}", file=sys.stderr)
        return 2

    with tempfile.TemporaryDirectory() as d:
        root = Path(d)
        (root / "outer").mkdir()
        (root / "outer/flake.nix").write_text(OUTER)
        (root / "nube").mkdir()
        (root / "nube/flake.nix").write_text(FLAKE)
        (root / "nube/flake.lock").write_text(STALE_LOCK)
        # Committed, since nix reads a flake in a git repo through git.
        subprocess.run(["git", "init", "-q", d], check=True)
        subprocess.run(["git", "-C", d, "add", "."], check=True)
        subprocess.run(["git", "-C", d, "-c", "user.name=suite", "-c", "user.email=suite@qixos.invalid",
                        "commit", "-q", "-m", "fixture"], check=True)

        relock = subprocess.run(["qixos-rebuild", "--flake", f"{d}/outer#local", "relock"])
        if relock.returncode != 0:
            print(f"qixos-rebuild relock exited {relock.returncode}", file=sys.stderr)
            return 1

        lock = (root / "nube/flake.lock").read_text()
    try:
        locked = json.loads(lock)["nodes"]["fixture"]["locked"]
    except (ValueError, KeyError):
        print(f"the local flake's lock is not a lock of the fixture input: {lock!r}", file=sys.stderr)
        return 1
    if locked.get("rev") in (None, STALE_REV):
        print(f"the local flake was not re-locked: {locked}", file=sys.stderr)
        return 1

    print(f"the local flake is locked at {locked['rev']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
