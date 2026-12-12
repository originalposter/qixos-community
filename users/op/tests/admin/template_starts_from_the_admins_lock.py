#!/usr/bin/env python3
"""A switch without --update leaves the template's lock at the pins of the admin's lock.

The inline realm config keeps a lock for its family that pins the input `fixture` to a
commit that does not exist. The scenario's own apply runs with --update, which moves
every input to a real commit for that one switch. So the pin can only be in the
template's lock afterwards if the switch here put it there, starting from the admin's lock.

usage: template_starts_from_the_admins_lock.py <flake-ref> <template>
"""
import subprocess
import sys

import harness

LOCK = "/var/qixos/flake/flake.lock"
PIN = "1" * 40


def pins(template):
    """How many times the template's lock names the pin, or what went wrong reading it."""
    # One string, because ssh hands its arguments to a shell on the other side.
    found = harness.ssh(template, f"grep -c {PIN} {LOCK}")
    return found.stdout.strip() or found.stderr.strip()


def main(argv):
    if len(argv) != 3:
        print(f"usage: {argv[0]} <flake-ref> <template>", file=sys.stderr)
        return 2
    flake, template = argv[1], argv[2]

    # Left running for the switch, which runs on this same template.
    if not harness.boot(template):
        return 1
    before = pins(template)
    if before != "0":
        harness.shut_down(template)
        print(f"{LOCK} on {template} has the pin before the switch, so this proves nothing about the switch: {before}", file=sys.stderr)
        return 1

    result = subprocess.run(["qixos-rebuild", "--flake", flake, "switch", "--only", template], capture_output=True, text=True)
    if result.returncode != 0:
        print("the switch failed:", file=sys.stderr)
        print((result.stdout + result.stderr).strip(), file=sys.stderr)
        return 1

    if not harness.boot(template):
        return 1
    after = pins(template)
    harness.shut_down(template)

    if after != "1":
        print(f"{LOCK} on {template} does not have the pin from the admin's lock: {after}", file=sys.stderr)
        return 1
    print("the template's lock has the pin from the lock kept with the realm config")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
