#!/usr/bin/env python3
"""qixos-rebuild relock keeps a lock for an inline family, and --input moves one input of it.

The fixture is a git repo made here on the admin. It holds a realm config with one inline
standalone, and a lock for it that pins two of its three inputs to a commit that does not
exist. After `relock --input fixture` that input is at a real commit, fetched by a
disposable. The other pinned input is where it was, and the input the lock did not have
is in it.

It needs the README's qixos.LockFlakes line for the admin, a qixos-rebuild with
`relock --input` on PATH, and a lock nube built with a core that has it (see QIXCORE in
the README).

usage: admin_relocks_an_inline_family.py
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

NUBE = "test-smoke-relock-inline"

# Small repos, and git rather than github:, so the fetches cost nothing against GitHub's
# API limit. Relock only resolves inputs, so `nixpkgs` and `qixCore` need not be either.
URL = "https://github.com/nix-systems/{repo}"
REPOS = {"nixpkgs": "x86_64-linux", "qixCore": "aarch64-linux", "fixture": "default"}

REALM = """{
  outputs = { ... }: {
    qixosConfigurations.inline = {
      managementTag = "created-by-qixos-admin-test";
      baseTemplate = "qixos-admin-test-base-template";
      standaloneNubes.%s = {
        properties.label = "red";
        inputs = {
%s
        };
        nube = i: { modules = [ ]; };
      };
    };
  };
}
""" % (NUBE, "\n".join(
    f'          {name} = {{ url = "git+{URL.format(repo=repo)}"; flake = false; }};' for name, repo in REPOS.items()))

# No fetch gives this commit, and nix does not fetch an input it is not asked to update.
PIN = "1" * 40


def pinned(repo):
    url = URL.format(repo=repo)
    return {
        "flake": False,
        "locked": {"lastModified": 1, "narHash": "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
                   "rev": PIN, "type": "git", "url": url},
        "original": {"type": "git", "url": url},
    }


LOCK = json.dumps({
    "nodes": {
        "nixpkgs": pinned(REPOS["nixpkgs"]),
        "fixture": pinned(REPOS["fixture"]),
        "root": {"inputs": {"nixpkgs": "nixpkgs", "fixture": "fixture"}},
    },
    "root": "root",
    "version": 7,
}, indent=2) + "\n"


def main(argv):
    if len(argv) != 1:
        print(f"usage: {argv[0]}", file=sys.stderr)
        return 2

    with tempfile.TemporaryDirectory() as d:
        root = Path(d)
        (root / "families").mkdir()
        (root / "flake.nix").write_text(REALM)
        (root / f"families/{NUBE}.lock").write_text(LOCK)
        # Committed, since nix reads a flake in a git repo through git.
        subprocess.run(["git", "init", "-q", d], check=True)
        subprocess.run(["git", "-C", d, "add", "."], check=True)
        subprocess.run(["git", "-C", d, "-c", "user.name=suite", "-c", "user.email=suite@qixos.invalid",
                        "commit", "-q", "-m", "fixture"], check=True)

        relock = subprocess.run(["qixos-rebuild", "--flake", f"{d}#inline", "relock", "--input", "fixture"])
        if relock.returncode != 0:
            print(f"qixos-rebuild relock --input fixture exited {relock.returncode}", file=sys.stderr)
            return 1

        lock = (root / f"families/{NUBE}.lock").read_text()
    try:
        nodes = json.loads(lock)["nodes"]
        revs = {name: nodes[nodes["root"]["inputs"][name]]["locked"].get("rev") for name in REPOS}
    except (ValueError, KeyError, TypeError):
        print(f"the family's lock does not pin the three inputs: {lock!r}", file=sys.stderr)
        return 1
    if revs["fixture"] in (None, PIN):
        print(f"the named input was not moved: {revs}", file=sys.stderr)
        return 1
    if revs["nixpkgs"] != PIN:
        print(f"an input that was not named moved: {revs}", file=sys.stderr)
        return 1
    if revs["qixCore"] in (None, PIN):
        print(f"the input the lock did not have was not added: {revs}", file=sys.stderr)
        return 1

    print(f"fixture moved to {revs['fixture']}, nixpkgs stayed, qixCore was added at {revs['qixCore']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
