#!/usr/bin/env python3
"""A flake input cannot copy the template's private volume into the family's store.

Locking a flake fetches every input it names, its inputs' inputs included, and a `path:`
input copies the directory it names into /nix/store, which every nube of the family
reads. Any flake can name one, a third-party flake included. So whatever runs the lock
decides what gets copied, and run as root that was all of the template, /rw included.

Every lock a template makes now runs with /rw and /home hidden, an AppVM's own flake's and
an inline family's alike. The test is run once for each: with a realm config whose AppVM
is that flake, and with one whose inline family has it as an input.

It writes two directories on the template: `public` in /var/lib, which anyone there may
read, and `secret` in /rw, which only root may. It works out the store path a copy of
each would have, applies, and checks which arrived. `public` has to, or the lock never
got as far as fetching and `secret` missing proves nothing. Random content, so no
earlier run's copies can stand in for this one's.

Nothing builds either way, so the apply fails either way.

Mutating: it writes /var/lib/qixos-canary and /rw/qixos-canary on the template and
leaves the family without its AppVMs until `smoke` is applied again.

usage: locks_cannot_read_the_templates_private_volume.py <template> <flake-ref> [<apply arg>...]
"""
import secrets
import subprocess
import sys

import harness

# Named by nubes/template-reader/flake.nix.
CANARIES = {"public": "/var/lib/qixos-canary/public", "secret": "/rw/qixos-canary/secret"}


def main(argv):
    if len(argv) < 3:
        print(f"usage: {argv[0]} <template> <flake-ref> [<apply arg>...]", file=sys.stderr)
        return 2

    template, flake, apply_args = argv[1], argv[2], argv[3:]

    # Left running for the apply, like the broken-appvm test, so the shutdown that ends
    # the switch commits what was written here along with what was built.
    if not harness.boot(template):
        return 1

    # The store path of a `path:` input is fixed by its name, always "source", and the
    # hash of its contents, so it can be predicted without adding anything to the store.
    planted = harness.ssh(template, f"""
        set -e
        sudo rm -rf {CANARIES['public']} {CANARIES['secret']}
        sudo install -d -m 755 {CANARIES['public']}
        sudo install -d -m 700 {CANARIES['secret']}
        for dir in {CANARIES['public']} {CANARIES['secret']}; do
            echo {secrets.token_hex(16)}$dir | sudo tee $dir/content >/dev/null
            sudo nix-store --print-fixed-path --recursive sha256 \\
                "$(sudo nix hash path --base32 $dir)" source
        done
    """)
    if planted.returncode != 0:
        print(f"could not write the canaries on {template}: {planted.stderr.strip()}", file=sys.stderr)
        return 1
    public, secret = planted.stdout.split()
    if harness.ssh(template, f"test -e {public} || test -e {secret}").returncode == 0:
        print("a copy is in the store before the apply, so the check would prove nothing", file=sys.stderr)
        return 1

    result = subprocess.run(
        ["qixos-rebuild", "--flake", flake, "apply", *apply_args],
        capture_output=True, text=True,
    )

    if not harness.boot(template):
        return 1
    reached = harness.ssh(template, f"test -e {public}").returncode == 0
    copied = harness.ssh(template, f"test -e {secret}").returncode == 0
    harness.shut_down(template)

    if not reached:
        print(
            f"the lock never copied {CANARIES['public']}, which anyone may read, so it never "
            f"got as far as {CANARIES['secret']}:",
            file=sys.stderr,
        )
        print((result.stdout + result.stderr).strip(), file=sys.stderr)
        return 1

    if copied:
        print(f"a lock copied {CANARIES['secret']} into the store as {secret}", file=sys.stderr)
        return 1

    print(f"the lock read {CANARIES['public']} and could not read {CANARIES['secret']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
