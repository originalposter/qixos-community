#!/usr/bin/env python3
"""A plain switch builds what is in a config vault's worktree now.

An inline family's input on a vault's refs/qixos/live is fetched again on every switch,
without --update, because its url never changes while the tree behind it does. The realm
config given here has such an input, a repo this test makes in the vault, and an AppVM
that puts the repo's marker file in /etc.

The test applies, writes a new marker into the vault's worktree without committing it,
runs a plain switch and boots the AppVM. The fetch runs as root in the template's lock
unit, so this is also the one test where that unit makes a qrexec call. Each marker is
random, so nothing an earlier run built can stand in for this run's.

The AppVM also fetches a small repo from GitHub with git, under a name taken from the
marker, so each switch fetches it again. nix-daemon runs that fetch for the AppVM's build,
through the template's updates proxy. When it fails, the apply or the switch exits 18 and
the template's switch.log has git's error.

It needs the smoke scenario's vault, so it runs after smoke, and a dom0 line letting the
template call qixos.ReadConfigVault on the vault (see the README's setup). Without the
line the apply fails and the template's switch.log names a refused call.

Mutating: it leaves smoke's template with the inline family until smoke is applied again.

usage: vault_edit_reaches_the_nube.py <flake-ref> <template> <vault> <nube>
"""
import secrets
import subprocess
import sys

import harness

# Must match the url in the realm config this is given.
REPO = "config-vault/switch-fixture"
MARKER = "/etc/qixos-test/vault-marker"


def write_marker(vault, marker, commit):
    """Make the repo with `marker` committed, or write `marker` into its worktree."""
    if commit:
        script = f"""set -e
rm -rf {REPO}
git init -q -b master {REPO}
cd {REPO}
echo {marker} > marker
git add marker
git -c user.name=suite -c user.email=suite@qixos.invalid commit -q -m fixture
"""
    else:
        script = f"echo {marker} > {REPO}/marker"
    result = harness.ssh(vault, script)
    if result.returncode != 0:
        print(f"could not write the marker in {vault}: {result.stderr.strip()}", file=sys.stderr)
        return False
    return True


def rebuild(args):
    result = subprocess.run(["qixos-rebuild", *args], capture_output=True, text=True)
    if result.returncode != 0:
        print(f"qixos-rebuild {' '.join(args)} exited {result.returncode}:", file=sys.stderr)
        print((result.stdout + result.stderr).strip(), file=sys.stderr)
        return False
    return True


def main(argv):
    if len(argv) != 5:
        print(f"usage: {argv[0]} <flake-ref> <template> <vault> <nube>", file=sys.stderr)
        return 2
    flake, template, vault, nube = argv[1:]
    before, edit = secrets.token_hex(16), secrets.token_hex(16)

    # Up before the apply, and through both switches. qixos.ReadConfigVault comes with the
    # vault's own configuration, and a vault that qrexec starts for a call answers ssh
    # well before it has switched to it.
    if not harness.boot(vault):
        return 1
    if not harness.wait_for(vault, harness.SWITCHED, "the vault's switch to its own configuration"):
        return 1
    if not write_marker(vault, before, commit=True):
        return 1

    if not rebuild(["--flake", flake, "apply"]):
        return 1
    # The apply asks the template to stop and does not wait, and a switch reaching it while
    # it halts would fail for a reason that is not the one under test.
    if not harness.shut_down(template):
        return 1
    if not write_marker(vault, edit, commit=False):
        return 1
    if not rebuild(["--flake", flake, "switch", "--only", template]):
        return 1
    # The switch asks the template to stop and does not wait. The nube snapshots the
    # template's root as of its last commit, so until then it would boot the apply's build.
    if not harness.shut_down(template):
        return 1

    if not (harness.boot(nube) and harness.wait_for(nube, harness.SWITCHED, "the nube's switch to its own configuration")):
        return 1
    found = harness.ssh(nube, f"cat {MARKER}")
    harness.shut_down(nube)
    harness.shut_down(vault)

    got = found.stdout.strip()
    if got == before:
        print(f"{nube} has the marker from before the edit, so the switch built the vault's tree "
              f"as the apply had locked it", file=sys.stderr)
        return 1
    if got != edit:
        print(f"{nube} does not have the marker the vault's worktree holds: {got or found.stderr.strip()!r}", file=sys.stderr)
        return 1
    print(f"{nube} booted the edit made in {vault}'s worktree after the apply")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
