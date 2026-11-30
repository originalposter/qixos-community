#!/usr/bin/env python3
"""qixos-rebuild relock re-locks a vault flake built from refs/qixos/live.

The fixture is a repo in the vault holding a flake with a stale lock, which the outer
config names with ref=refs/qixos/live. After a relock it holds a real lock, fetched by a
disposable and written into the vault's worktree. Which flakes are left alone is for
qixos core's unit tests.

It needs the qixos.RelockConfigVault and qixos.LockFlakes lines from the README's dom0
setup. Without the first the relock exits 1 saying dom0 refused; without the second the
vault's log says the disposable call failed with 126. It runs the qixos-rebuild on PATH,
which needs `relock` (see QIXCORE in the README); without it the relock exits 2.

usage: vault_relocks_live_flakes.py <vault> <outer-config>
"""
import json
import subprocess
import sys

import harness

# Must match the urls in the outer config this is given.
REPO = "config-vault/relock-fixture"

# Small, and git rather than github:, so the fetch costs nothing against GitHub's API
# limit.
FLAKE = """{
  inputs.fixture = { url = "git+https://github.com/nix-systems/default"; flake = false; };
  outputs = { ... }: { };
}
"""

# A rev of zeros, which no real fetch writes. nix replaces it without fetching it.
STALE_REV = "0" * 40
STALE_LOCK = json.dumps({
    "nodes": {
        "fixture": {
            "flake": False,
            "locked": {
                "lastModified": 1,
                "narHash": "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
                "rev": STALE_REV,
                "type": "git",
                "url": "https://github.com/nix-systems/default",
            },
            "original": {"type": "git", "url": "https://github.com/nix-systems/default"},
        },
        "root": {"inputs": {"fixture": "fixture"}},
    },
    "root": "root",
    "version": 7,
}, indent=2) + "\n"


def make_fixture(vm):
    """A fresh repo with the flake committed."""
    script = f"""set -e
rm -rf {REPO}
git init -q -b master {REPO}
cd {REPO}
mkdir live
cat > live/flake.nix <<'FLAKE'
{FLAKE}FLAKE
cat > live/flake.lock <<'LOCK'
{STALE_LOCK}LOCK
git add .
git -c user.name=suite -c user.email=suite@qixos.invalid commit -q -m fixture
"""
    result = harness.ssh(vm, script)
    if result.returncode != 0:
        print(f"could not make the fixture in {vm}: {result.stderr.strip()}", file=sys.stderr)
        return False
    return True


def lock_in_vault(vm, flake_dir):
    result = harness.ssh(vm, f"cat {REPO}/{flake_dir}/flake.lock")
    return result.stdout if result.returncode == 0 else None


def main(argv):
    if len(argv) != 3:
        print(f"usage: {argv[0]} <vault> <outer-config>", file=sys.stderr)
        return 2
    vm, outer_config = argv[1:]

    if not harness.boot(vm):
        return 1
    # qixos.RelockConfigVault is the vault's own config's, so it exists once the vault
    # has switched to it, and ssh answers well before that.
    if not harness.wait_for(vm, harness.SWITCHED, "the vault's switch to its own configuration"):
        return 1
    if harness.ssh(vm, f"systemctl is-failed --quiet {harness.SWITCH_UNIT}").returncode == 0:
        print(f"{vm}: its switch to its own configuration failed, so it has no "
              "qixos.RelockConfigVault", file=sys.stderr)
        return 1
    if not make_fixture(vm):
        return 1

    relock = subprocess.run(["qixos-rebuild", "--flake", outer_config, "relock"])
    if relock.returncode != 0:
        print(f"qixos-rebuild relock exited {relock.returncode}", file=sys.stderr)
        return 1

    live = lock_in_vault(vm, "live")
    try:
        locked = json.loads(live)["nodes"]["fixture"]["locked"]
    except (TypeError, ValueError, KeyError):
        print(f"the live flake's lock is not a lock of the fixture input: {live!r}", file=sys.stderr)
        return 1
    if locked.get("rev") in (None, STALE_REV):
        print(f"the live flake was not re-locked: {locked}", file=sys.stderr)
        return 1

    print(f"{vm}: the live flake is locked at {locked['rev']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
