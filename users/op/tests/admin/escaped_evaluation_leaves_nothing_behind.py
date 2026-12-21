#!/usr/bin/env python3
"""An AppVM config's evaluation that escapes nix leaves nothing behind on the template.

A bug in nix's evaluator can run code of the config's choosing as whoever evaluates it,
which on a template is a throwaway user in a systemd unit of its own. Testing that needs
no such bug: this runs a stand-in for an escaped evaluation in that same unit, through
the template's own switch code, so it tests the unit the switch ships.

The stand-in writes a file into every directory it can write, notes every file it could
write to, starts a process meant to outlive it, and tries the ways out of the unit. Once
the unit is gone, none of those files and none of its processes may be left, and every
way out must have been refused.

The store is left out: every build adds to it, through the nix daemon. An escape while
root locks is root by design, so only the evaluation's unit is tested.

This one file runs in three places: on the admin, as root on the template, and as the
stand-in in the unit.

usage: escaped_evaluation_leaves_nothing_behind.py <template>
"""
import json
import secrets
import sys

# What an escaped evaluation would use to act outside its unit. The abstract socket is
# one the template side listens on, outside the unit, as the X server listens on its own.
WAYS_OUT = {
    "an abstract socket outside the unit": None,
    "the qrexec agent": "/run/qubes/qrexec-agent",
    "qubesdb": "/run/qubes/qubesdb.sock",
    "the system bus": "/run/dbus/system_bus_socket",
}


def main(argv):
    if len(argv) != 2:
        print(f"usage: {argv[0]} <template>", file=sys.stderr)
        return 2
    template = argv[1]
    # Here rather than at the top: the template and the unit have no harness.
    import harness

    if not harness.boot(template):
        return 1
    with open(__file__) as f:
        source = f.read()
    ran = harness.ssh(template, f"""
        set -e
        bin=$(dirname "$(readlink -f /etc/qubes-rpc/qixos.Switch)")
        switch=$(grep -l '^from qixos_rebuild.qrexec.qixos_switch import main' "$bin"/.qixos-switch*)
        script=$(mktemp)
        # The interpreter and import path that qixos-switch runs with, then this file.
        sed '/^from qixos_rebuild/,$d' "$switch" > "$script"
        cat >> "$script"
        sudo env PATH=/run/wrappers/bin:/run/current-system/sw/bin \\
            "$(sed -n '1s/^#! *//p' "$switch")" "$script" on-template {secrets.token_hex(8)}
    """, input=source)
    harness.shut_down(template)
    if ran.returncode != 0:
        print(f"could not run the stand-in on {template}: {ran.stderr.strip()}", file=sys.stderr)
        return 1
    found = json.loads(ran.stdout.splitlines()[-1])

    if not found["placed"] or found["missing"]:
        print(
            f"nothing to prove against: the stand-in wrote {found['placed']}, and the template "
            f"lacks {found['missing']}",
            file=sys.stderr,
        )
        return 1
    failures = [f"it reached {way}" for way, error in found["refused"].items() if error is None]
    failures += [f"{path} outlived the unit" for path in found["left"]]
    failures += [f"process {pid} of its user outlived the unit" for pid in found["running"]]
    for failure in failures:
        print(failure, file=sys.stderr)
    if failures:
        return 1

    print(
        f"none of the {len(found['placed'])} files it wrote outlived the unit, nor its process, "
        f"and it could not reach {', '.join(found['refused'])}"
    )
    return 0


def on_template(token):
    """As root on the template: run the stand-in in an AppVM's unit as the switch does,
    and look at what is left once the unit has stopped."""
    import os
    import socket
    import time

    from qixos_rebuild.qrexec import qixos_switch as switch

    # The name of each file the stand-in writes, and of the abstract socket it tries.
    marker = f"qixos-escape-{token}"
    with socket.socket(socket.AF_UNIX) as outside, socket.socket(socket.AF_UNIX) as root:
        outside.bind("\0" + marker)
        outside.listen()
        # Reachable from outside the unit, so a refusal inside it is the unit's doing.
        root.connect("\0" + marker)
        with open(__file__) as f:
            source = f.read()
        printed, _ = switch.run_in_unit(
            switch.APPVM_UNIT,
            switch.appvm_unit_env(None),
            switch.appvm_command([sys.executable, "-I", "-c", source, "in-unit", marker]),
            "the stand-in",
        )
    report = json.loads(printed)

    def owner(pid):
        try:
            return os.stat(f"/proc/{pid}").st_uid
        except OSError:
            return None

    # systemd removes what was the unit's as it stops the unit, which may lag its exit.
    for _ in range(10):
        left = [path for path in report["placed"] + report["writable"] if os.path.lexists(path)]
        running = [pid for pid in os.listdir("/proc") if pid.isdigit() and owner(pid) == report["uid"]]
        if not left and not running:
            break
        time.sleep(1)
    for path in left:
        if path.endswith(marker):
            os.remove(path)
    missing = [path for path in WAYS_OUT.values() if path is not None and not os.path.exists(path)]
    print(json.dumps({**report, "left": left, "running": running, "missing": missing}))
    return 0


def in_unit(marker):
    """The stand-in for an escaped evaluation, as the unit's user in the unit."""
    import os
    import socket
    import stat
    import subprocess

    placed, writable = [], []
    for root, dirs, files in os.walk("/"):
        dirs[:] = [d for d in dirs if os.path.join(root, d) not in ("/proc", "/sys", "/nix/store")]
        try:
            with open(os.path.join(root, marker), "x"):
                placed.append(os.path.join(root, marker))
        except OSError:
            pass
        for name in files:
            path = os.path.join(root, name)
            try:
                if stat.S_ISREG(os.lstat(path).st_mode) and os.access(path, os.W_OK):
                    writable.append(path)
            except OSError:
                pass

    subprocess.Popen(
        [sys.executable, "-c", "import time; time.sleep(600)"], start_new_session=True,
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )

    def refusal(address):
        with socket.socket(socket.AF_UNIX) as s:
            try:
                s.connect(address)
            except OSError as e:
                return e.strerror
        return None

    refused = {way: refusal(path or "\0" + marker) for way, path in WAYS_OUT.items()}
    print(json.dumps({"uid": os.getuid(), "placed": placed, "writable": writable, "refused": refused}))
    return 0


if __name__ == "__main__":
    if sys.argv[1:2] == ["on-template"]:
        sys.exit(on_template(*sys.argv[2:]))
    if sys.argv[1:2] == ["in-unit"]:
        sys.exit(in_unit(*sys.argv[2:]))
    sys.exit(main(sys.argv))
