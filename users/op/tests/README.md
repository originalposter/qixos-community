# qixos test suite

Tests that need real qubes. qixos core keeps what runs without them: pytest over the pure
parts of `qixos-rebuild`, and nix-level tests of `mkNubeCluster` against synthetic input.
See [The core suite](#the-core-suite).

## Architecture

### Concepts

**Test** - a program that exits zero or non-zero. Nothing else is asked of it.

Two kinds, by what they need to run.

**Unit test** - needs no qubes. Pytest over the pure parts of `qixos-rebuild`, in the qixos
repo, run by that package's check phase. Everything below is a **nube test**: it needs a
real fleet, and comes in the two shapes that follow.

**Admin test** - a nube test that runs on the test admin. Reads qubes-level state through
the admin API and reaches into nubes over ssh when it has to. Owns anything spanning two
nubes, and anything asserting on what survives a reboot, since a test inside a nube cannot
outlive its own context.

**In-nube test** - a nube test that runs inside the nube that declares it. A module
assigns to `qixosTests.tests` in a file it imports alongside itself, putting it on `$PATH`
behind `run-tests`. Tests then sit next to the logic they cover and read that module's
options instead of duplicating its defaults. Any nube importing the module gets them by
setting `qixosTests.enable`.

**Scenario** - a fleet state and the tests that read it. Its `setup` is the realm config to
apply before they run, or `None` when its tests apply for themselves.

**Runner** - `run`, the only orchestrator. Walks the scenarios in order, applies each one's
setup, runs its tests, prints one report and exits non-zero if anything failed.

### How they fit together

Admin and in-nube tests are siblings gathered by one program, not nested frameworks. For
each scenario the runner halts every suite qube, applies the setup if there is one, halts
them again so the template commits the root volume its AppVMs snapshot, then runs the
tests and prints `PASS`/`FAIL <scenario>/<test>` for each.

An in-nube test is reached over `qubes.Ssh`, so there is no report service to write and
the script a human runs by hand while debugging is the one the runner invokes. The runner
boots the nube, asks `run-tests --list`, runs `run-tests`, and reconciles what came back
against what was declared. Anything declared but not reported is a failure, which is what
stops a nube that died partway through looking green.

Four invariants hold this together:

- **Applying a scenario evicts the previous one's AppVMs.** That is what keeps scenarios
  from depending on each other. Qubes without `deleteOnRemoval` survive it, templates
  included, so a cluster template is cloned and built once rather than once per scenario.
  It is also the one channel by which scenarios contaminate each other: a test that writes
  to a template writes to shared state.
- **Every scenario runs, including after a failure.** Stopping early would strand later
  ones behind tests that are red on purpose until the bug they describe is fixed.
- **A nube is rebooted before its tests run.** An AppVM takes its config and its root
  volume at boot, so one that was already up when the template switched carries neither.
- **The runner waits for ssh and for an AppVM's switch to its own configuration.** What
  else a nube needs depends on its tests, so each waits for its own preconditions. A nube
  answers ssh well before it has an X server.

Where a new test goes depends on whether apply is part of what it tests. If it is, the test
owns the apply and gets a scenario of its own with no setup, because running apply
invalidates the fleet every other test in that scenario is reading. If it is not, it joins
a scenario with a setup and must not run `qixos-rebuild apply` itself.

### Isolation

A separate management qube, `qixos-admin-test`, with its own management tag that dom0
applies and nothing can forge. Every policy line is scoped to that tag, so a test run
cannot reach a production nube. It clones its own base template, so it shares no root
volume with the production admin. Every qube the suite creates is named `test-*`, and
teardown goes by that prefix rather than by the management tag, which is also on the admin,
its base template and any deliberately kept cluster template.

### Where things live

| path | what |
| --- | --- |
| `run` | the orchestrator. `SCENARIOS` is the wiring |
| `to-test-admin` | ships this tree to `qixos-admin-test` and drives it |
| `admin/` | admin tests, one file each, runnable by hand |
| `admin/harness.py` | ssh transport, power controls, and the reads several tests share |
| `runner.nix` | the in-nube half: turns `qixosTests.tests` into `run-tests` |
| `nubes/<name>/` | inner configs the scenarios build |
| `realm-configs/<name>/` | fleet definitions a scenario's `setup` applies |

`runner.nix` sits inside op's flake because a module cannot import across a flake boundary,
so a harness anywhere else could not be pulled in by the module whose tests it carries.

## Setup: dom0 policy the tester must add

Seven lines no config in this repo can install for you, because dom0 policy is dom0's. Put
them in `/etc/qubes/policy.d/56-qixos-test-ssh.policy`, after the `55-` file `install.sh`
writes:

```
qubes.Ssh               * qixos-dev-nube           qixos-admin-test                          allow
qubes.Ssh               * qixos-admin-test         @tag:created-by-qixos-admin-test          allow
qubes.VMShell           * qixos-admin-test         @dispvm:@tag:created-by-qixos-admin-test  allow
qixos.RelockConfigVault * qixos-admin-test         test-smoke-config-vault                   allow
qixos.LockFlakes        * test-smoke-config-vault  @dispvm  allow target=@dispvm:test-smoke-nube
qixos.LockFlakes        * qixos-admin-test         @dispvm  allow target=@dispvm:test-smoke-nube
qixos.ReadConfigVault   * test-smoke-template      test-smoke-config-vault                   allow
```

The first points *into* the test admin from an ordinary development nube, so driving the
suite does not require sitting in dom0 or at the console. It is a real grant: a shell in
`qixos-admin-test` is effectively root there, and that qube can create and destroy any qube
under its tag. Delete the file to revoke. The second is the runner reaching test nubes,
scoped to the management tag so a scenario can create a nube and reach it without a policy
edit.

The third is for `dispvm-boots-its-appvm-config`. A disposable is named when it starts, so
there is no `<name>.qube` to ssh to and a qrexec call is the only handle. The
`@dispvm:@tag:` form bounds it to disposables based on a qube this admin made. It does not
belong in the `55-` file: a production admin has no reason to start disposables.

The fourth and fifth are for `vault-relocks-live-flakes`: the admin asking the vault
to re-lock, and the vault having that done in a disposable. The sixth is for
`admin-relocks-a-local-flake` and `admin-relocks-an-inline-family`, the admin calling the
disposable itself. `test-smoke-nube`
is the lock nube because it already has a netvm and `templateForDispvms`, so the suite
builds nothing extra for it.

The seventh is for `vault-edit-reaches-the-nube`: the template fetching a family's input
from the vault while it switches.

## Using it

From a dev nube. No commit is involved; the working tree goes over as it stands.

```
./to-test-admin push     ship the tree and stop there
./to-test-admin test     ship and run the whole suite
./to-test-admin demo     ship and apply the split password demo
```

To run a qixos core change before it is pushed anywhere, name the checkout:

```
QIXCORE=~/qix-n-friends/qixos ./to-test-admin test
```

That working tree is shipped as well, uncommitted changes included, and on the admin each
flake under `nubes/` has its `qixCore` input pointed at it. Nothing changes in this
checkout, and the next push without `QIXCORE` puts the nubes back on the pin they are
committed with. A template's `qixos.Switch` is the one its last switch installed, so a
change to the switch itself takes two applies to show: the first installs it and the
second runs it.

`test` also runs the suite with that core's `qixos-rebuild` first on `PATH`, since the
admin's own comes from the admin's pin. A narrower run under `QIXCORE` needs the same by
hand:

```
ssh qixos-admin-test.qube "cd qixos-community \
  && nix build path:./qixos-core-under-test#qixos-rebuild -o /tmp/qixos-rebuild-under-test \
  && PATH=/tmp/qixos-rebuild-under-test/bin:\$PATH ./users/op/tests/run <scenario>"
```

On the admin:

```
./run                      every scenario
./run <scenario>           one scenario. Nothing after it applies, so its nubes stay up
./run <scenario> <test>    one test, with its scenario's setup still applied first
./run --help               list scenarios and their tests
```

Straight from a nube, with no apply at all, which is the fastest loop while debugging:

```
ssh <nube>.qube run-tests           every test the nube declares
ssh <nube>.qube run-tests --list    names only
ssh <nube>.qube run-tests <name>    one
```

## Adding a test

### Which kind

In-nube unless it cannot be. Those are cheaper to run, live next to the code they cover,
and can read their module's options instead of duplicating its defaults.

It has to be an admin test if it spans two nubes, if it has to survive the destruction of
its own context by a reboot, a shutdown or the switch, or if it acts with privilege the
nube lacks, such as power control or the admin API.

Then, separately: is `qixos-rebuild apply` part of what you are testing? If it is, the test
owns the apply and needs a scenario of its own with `setup=None`, because running apply
invalidates the fleet every other test in a scenario is reading. If it is not, it joins a
scenario that has a setup and must not run `qixos-rebuild apply` itself.

### An admin test

1. An executable under `admin/`, named for the property it asserts, in snake_case:
   `appvm_host_keys_are_not_the_templates.py`, not `test_*.py`. `run` executes the file
   directly, so it needs its `#!/usr/bin/env python3` and its exec bit.
2. Take the qubes it reads as arguments rather than hardcoding them, so it stays runnable
   by hand while debugging. Exit 0 for pass, 1 for fail, 2 for a usage error.
3. `import harness` for the transport and the power controls: `harness.boot(vm)` for a
   nube that must be freshly booted, `harness.ssh(vm, script)` to run something in it,
   `harness.shut_down` and `harness.start` when you need the halves separately.
4. Reads that a second test needs go in `harness.py`. Nothing there asserts: a helper
   returns what it found, or `None` if it could not look, and the test decides what that
   means.
5. Wire it into a scenario in `SCENARIOS`, in `run`:

   ```python
   ("ssh-keys-persist", lambda: admin_test(
       "./users/op/tests/admin/ssh_host_keys_survive_reboot.py",
       "test-smoke-ssh-a",
   )),
   ```

   The label is kebab-case and is what the report prints. Paths are relative to the repo
   root, which `run` chdirs to whatever the caller's cwd.

### An in-nube test

1. A module declares its own tests, in `<module>-tests.nix` beside `<module>.nix`.
   `<module>.nix` imports it, along with `../../tests/runner.nix`:

   ```nix
   imports = [
     ../../tests/runner.nix
     ./receiver-tests.nix
   ];
   ```

2. Assign to `qixosTests.tests`. The attribute name must match a program at `bin/<name>`
   in its package, so one name identifies the test in the config, on disk, and in the
   report. The `mkTest` helper in the existing test files is the shape:

   ```nix
   qixosTests.tests = {
     password-paste-service-registered =
       mkTest "password-paste-service-registered" ''
         service=$(qixos-find-qrexec-service ${cfg.serviceName})
       '';
   };
   ```

3. Gate the whole block on the module's own enable option, so a nube that imports the
   module and leaves it off does not advertise tests that could not pass.
4. Name it kebab-case, prefixed by its family: `password-paste-*`, `password-menu-*`.
5. The nube needs `qixosTests.enable = true` to get `run-tests` on `$PATH`.
6. A test belonging to no module goes in the nube's config directly.
7. Nothing to add to `run` if a scenario already names that nube. Its `nube_tests` call
   picks up anything newly declared, and the declared-versus-reported reconciliation means
   a test that fails to run is reported rather than skipped.

### A new scenario

Prefer joining `smoke`. A new scenario costs another template clone and a full build.

1. An realm config at `realm-configs/<name>/flake.nix`, with every qube named
   `test-<name>-*` so teardown finds them by prefix.
2. Inner configs at `nubes/<name>/`, or point `localFlake` at an existing one.
3. A `Scenario` in `SCENARIOS`, with `setup` pointing at the realm config's flake output,
   or `setup=None` if its tests apply for themselves.

### Before you trust it

Watch it fail. `./run <scenario> <test>` reruns one test with its setup applied, and
`ssh <nube>.qube run-tests <name>` reruns one in-nube test with no apply at all. Then add
its line to the list below.

## The core suite

Unit tests, the ones that need no qubes, live in the qixos repo at
`core/qixos-rebuild/tests/`, run by the `qixos-rebuild` package's check phase.

```
nix develop -c pytest core/qixos-rebuild/tests -v    # working tree
nix build .#qixos-rebuild                            # what gates the package
```

A new test file needs `git add -N` first, or the build will not see it and will pass
without running it.

## Tests

Unit tests first, then the nube tests grouped by scenario, the fleet state they read. Each
group says which kind it holds.

### core

Unit tests. No qubes, no scenario. See [The core suite](#the-core-suite).

- `test_switch_protocol.py` - qixos-rebuild takes nothing from `qixos.Switch` but the
  exit status

### smoke

Fleet: `realm-configs/smoke`, one template and four AppVMs, inner configs in `nubes/smoke`.

**backups** (nube test, in-nube, `test-smoke-backup`). The nube is its own repo nube, and
restic runs the `qixos.ResticBackup` service directly, so the qrexec hop is not covered:
calling another test nube would need a policy line the suite does not ask for.

- `backup-key-derives-per-nube` - the same passphrase and name give the same password, and a different name or passphrase gives a different one
- `backup-key-derivation-is-unchanged` - a fixed passphrase and name still give the password and fingerprint they always have, since existing repositories depend on them
- `backup-repo-keeps-callers-apart` - the repository is chosen by the caller's qrexec name, and one caller cannot see another's
- `backup-repo-is-append-only` - a caller cannot forget its own snapshots through the service
- `backup-repo-uses-its-storage` - the repositories go at the storage path set in nix, with no rclone config file
- `backup-waits-for-restore` - a fresh nube does not back up until qixos-restore has run, which on an empty repo only turns backups on
- `backup-restores-what-it-backed-up` - a file removed after a backup comes back from qixos-restore with its owner and mode
- `backup-restore-keeps-changed-files` - a file changed since the backup is kept by a restore, and named
- `backup-restore-overwrite-replaces-changed-files` - with `--overwrite` it is replaced, and named
- `backup-new-starts-backups-on-an-empty-repo` - `qixos-restore --new` on an empty repository turns backups on without backing up immediately
- `backup-new-refuses-a-repo-with-snapshots` - `qixos-restore --new` refuses a repository that has snapshots, and leaves backups off
- `backup-is-manual-by-default` - no backup timer unless `qixosBackup.automatic` is set
- `backup-skips-caches` - `~/.cache`, `node_modules` and a directory with a CACHEDIR.TAG stay out of the backup

**ssh host key identity** (nube test, admin). One property, three assertions: an AppVM
should have an ssh identity of its own that it keeps. Regression tests for QIX-004 in qixos'
`docs/KNOWN_VULNERABILITIES.md`.

- `ssh-keys-not-the-templates` - an AppVM neither presents nor holds its template's host keys
- `ssh-keys-persist` - an AppVM keeps its host keys across a reboot. Masked by the above, since a key baked into the template survives a reboot too, so it runs after it
- `ssh-keys-distinct-per-nube` - two AppVMs of one cluster share no host key

**split password entry, receiver** (nube test, in-nube, `test-smoke-password`). The
receiver owns the clipboard, serves the username, and swaps in the password once the
username has been pasted. What makes it hard is that one Ctrl-V is not one selection
request, and that a client keeps what it was given until the selection changes hands.

- `password-paste-service-registered` - the qrexec service is registered
- `password-paste-hands-over-username-then-password` - the username is served first, the password after it has been pasted
- `password-paste-negotiation-then-fetch-is-one-paste` - asking which targets are on offer and then fetching is one paste, not two
- `password-paste-serves-one-burst-once` - two requests carrying one keystroke's timestamp are one paste
- `password-paste-groups-unstamped-requests-by-time` - requests stamped `CurrentTime` say nothing about their keystroke, so they group by the settle window
- `password-paste-late-requests-still-get-the-username` - a request stamped inside the username's ownership is answered with it however late it arrives
- `password-paste-takes-the-selection-again-for-the-password` - the handover retakes the selection, the only thing that tells a client its copy is stale
- `password-paste-no-username-means-no-handover` - a single-line payload is served as the password throughout, owner staying put
- `password-paste-clears-when-nobody-pastes` - nothing pasted at all clears the password rather than leaving it

**split password entry, menu** (nube test, in-nube, same nube). rofi, pass,
`qrexec-client-vm` and `qubesdb-read` are stood in for, and the stand-in records how it
was called.

- `password-menu-sends-the-username-then-the-password` - username, newline, password, nothing after it, compared byte for byte
- `password-menu-names-this-qube-to-dom0` - the call names this qube, which is what lets dom0 redirect it and what makes a policy that stopped redirecting fail closed
- `password-menu-without-the-flag-sends-only-the-password` - one line, the shape that tells the receiver to skip the handover
- `password-menu-username-is-what-follows-the-last-separator` - so a service name may contain one, and the entry is still looked up whole
- `password-menu-refuses-an-entry-without-a-username` - a hard error, decrypting nothing and sending nothing, rather than a quiet fall back to password-only

**audio** (nube test, in-nube, every smoke nube, since core turns it on wherever the gui
agent is). What reaches the audio qube cannot be heard from inside, so this stops at the
sink.

- `audio-default-sink-is-qubes` - what an application plays goes to the Qubes sink, which carries it to the audio qube

**task limit** (nube test, admin, `test-smoke-ssh-a`). Any nube shows this. Only
`infinity` passes; a number means someone chose a ceiling.

- `task-limit-not-from-boot-memory` - a nube's user units have no task limit sized by the RAM it booted with

**dns** (nube test, admin, `test-smoke-nube`). The plain smoke nube with a netvm, since
resolution has to leave the machine. Activates the nube's configuration, which is what
every boot does anyway, and checks the resolver still works. Asserts the state before as
well as after, or a nube that never resolved would pass it.

- `dns-survives-activation` - a nube's /etc/resolv.conf and its systemd-resolved both use the qubes nameservers, before and after its configuration is activated

**escaped evaluation** (template test, admin, `test-smoke-template`). Runs a stand-in for
an AppVM config's evaluation that escaped nix in the unit the template's own switch builds
AppVMs in, so it needs no nix bug and tests what that switch ships. Applies nothing, and
boots the template.

- `escaped-evaluation-leaves-nothing-behind` - once the unit is gone, nothing the stand-in wrote and none of its processes is left, and it could not reach an abstract socket outside the unit, the qrexec agent, qubesdb or the system bus

**standalone** (nube test, in-nube, `test-smoke-standalone`). A standalone nube on the
smoke template's configuration, kept between runs so only what changed is rebuilt. It boots
its own configuration rather than switching to one, so its AppVM switch has nothing to do
and must succeed anyway. Runs the shared in-nube tests, `appvm-switch-before-user-runtime-dir`
among them.

**nube as netvm** (nube test, admin, `test-smoke-netvm` serving `test-smoke-downstream`).
The netvm is one by `providesNetwork` alone, with the plain smoke nube's inner config.

- `netvm-nube-serves-downstream` - a qube whose netvm is a nube resolves names and fetches through it, which it can only do once the nube's firewall daemon has applied that qube's rules, and loses the network when that daemon stops

**disposable activation** (nube test, admin, `test-smoke-dvm`). Needs the third policy
line, so it runs near the end, before the relock tests.

- `dispvm-boots-its-appvm-config` - a disposable runs the configuration of the nube it was disposed from, not the template's, since its own generated name matches no config

**relocks** (nube test, admin). Each needs its policy lines above, the network, since a
disposable fetches the fixture's input, and a `qixos-rebuild` with `relock` (see `QIXCORE`
above). They run last.

- `vault-relocks-live-flakes` - `qixos-rebuild relock` re-locks a vault flake built from `refs/qixos/live`, read from the never-applied `relock` realm config in `realm-configs/smoke`
- `admin-relocks-a-local-flake` - `qixos-rebuild relock` re-locks a localFlake on the admin, from an realm config the test makes
- `admin-relocks-an-inline-family` - `qixos-rebuild relock --input` moves one input of an inline family's lock and keeps the others, from a realm config the test makes

### vault

Nube tests, admin. Its own scenario because its test applies. It runs right after smoke,
whose vault it needs, and before inline, whose apply removes the vault again.

- `vault-edit-reaches-the-nube` - an inline family's input on the vault's `refs/qixos/live`
  is fetched again by a plain switch, so an edit left uncommitted in the vault's worktree
  reaches the AppVM that reads it. Applies `inlineWithVault` from `realm-configs/inline`,
  which adds the vault to the inline family. Needs the seventh dom0 line. The AppVM's
  build also fetches a small GitHub repo with git, under a name new on every run, which
  tests that nix-daemon fetches through the template's updates proxy.

### inline

Fleet: `realm-configs/inline`, smoke's template and one AppVM, the cluster configured
inline in the realm config. Its own scenario because a cluster is inline or built from
flakes, not both. It runs after smoke, whose template it takes over until the next
apply of smoke, so that template already runs the core under test. Needs a qixos core
that knows inline clusters, on the admin and on the template.

- `admin-switches-itself` (admin test) - the realm config declares `admin`. Writes a value
  no earlier run used into the admin's config, switches the admin alone, and reads the
  value back from the running system, so a run cannot pass on what an earlier one left
- `inline-nube` (nube test, in-nube, `test-inline-nube`) - the AppVM boots and switches to
  a configuration written in the realm config, and runs the shared in-nube tests
- `inline-config-reaches-the-nube` - declared by that configuration with the file it
  checks for
- `template-starts-from-the-admins-lock` (nube test, admin) - a switch without `--update`
  leaves the template's lock at the pin in `families/test-smoke-template.lock`, a commit
  that does not exist, which the scenario's own `--update` apply had moved off

### broken-appvm

Nube tests, admin. Its own scenario because it applies, and its apply is meant to fail.
It applies `smoke` with one AppVM added that cannot be built, so it shares the smoke
template rather than cloning one, and clears the template's built AppVMs first so that
anything it finds afterwards was built by the switch under test.

- `one-broken-appvm-leaves-its-siblings-built` - an AppVM that fails to build leaves its siblings built and itself unbuilt, instead of failing the whole cluster
- `appvm-flake-cannot-read-the-templates-private-volume` - an AppVM's own flake naming a directory in the template's `/rw` as a flake input does not get it copied into the store, while a world-readable one beside it does. Applies the smoke template with that AppVM alone
- `inline-input-cannot-read-the-templates-private-volume` - the same for a flake an inline family has as an input, which the template locks as root. Applies the inline family with that input, without the admin

### properties

Nube tests, admin. Its own scenario because it applies, and because it removes the nube it
asserted on. Every value in the fixture differs from the qubes default on purpose: one
that matches proves nothing, since apply would set nothing and the check would still pass.

- `properties-match-expected` - a nube's qubes-level properties are what the realm config declared, across memory, maxmem, vcpus, autostart, includeInBackups, qrexecTimeout, shutdownTimeout, templateForDispvms, defaultDispvm and netvm

### idempotent

Nube tests, admin. Its own scenario because it applies, and a full apply builds every nube
in the cluster.

- `apply-is-idempotent` - applying an already converged config leaves nothing pending

### deletion

Nube tests, admin. Its own scenario because it applies, and it ends two nubes short. Owns
its fixture, so it runs alone. All three applies are `--no-switch`. The configs it applies
are derived from `smoke` in `realm-configs/smoke/flake.nix`.

- `dispvm-template-deletion-is-ordered` - a dispvm template and the nube naming it are removed together in whichever order qubes accepts, and removing the template alone is refused with both left standing; an AppVM moved to a family of its own and back lets apply delete that family's template

### volumes

Nube tests, admin. Its own scenario because it applies, a full one, since the filesystem
half only happens in a booted nube. A volume that grew while its filesystem stayed put
looks correct to `qvm-volume`. The nube is removed before the apply, so a floor an earlier
run already met cannot pass.

- `volumes-match-expected` - a nube's volumes are at least the size the realm config declared, and the filesystems on them grew to match

### oom

Nube tests, admin. Its own scenario because its apply is the thing under test, meant to be
killed part way.

- `oom-switch-reports-oom` - an OOM-killed switch is reported as an OOM, not a generic nixos-rebuild failure. Unfinished: nothing provokes the kill yet, so it returns early saying so
- `oom-heavy-cluster-switches-one-appvm-at-a-time` - a cluster whose four AppVMs each fit in the template's memory and do not fit together still switches, and every one of them is built. Its own cluster, `test-oom-seq-template`, since the one above is meant to fail

## Tests to write

**The switch.** A user unit in the AppVM config but not the template's gets started, asserted
absent before and present after. The GUI daemon is not restarted across the switch. The
switch job is not killed by its own activation script. The switch ran to completion. The
AppVM's toplevel is present in the template's store. Two AppVMs of one cluster differ while
sharing a store. A second boot converges the same way as the first.

**Switch inhibitors**, three of their own, since only `boot` and `dry-activate` skip the
pre-switch check and the AppVM switch runs `switch-to-configuration test`. A template's
`system.switch.inhibitors` matches every AppVM's in its cluster, checkable at eval time. A
divergence really does fail the switch rather than passing quietly. An inhibitor meant to
force `boot` on the template path fires when it should, keyed on something identical between
a template and its AppVMs but changing between generations.

**Secrets**, read from a sibling nube, which holds the same ciphertext and should still be
unable to read anything. A secret decrypted in one nube is not readable from a sibling. The
sentinel does not appear anywhere in the shared store. A sibling cannot decrypt, having the
ciphertext but not the identity. The decryption identity resolves to `/rw`, not the root
volume. No secrets on the root volume, as a whitelist of mutable non-store files so anything
new fails rather than having to be anticipated.

**Management boundary.** A `defaultDispvm` naming a qube outside qixos management is
refused. Written as a test rather than stated as a fact because it may well not hold: qrexec
policy checks the qube a call modifies, not the value that call carries, and the Admin API
documents constraining values as something an extension does rather than as built-in
behaviour. The include-file rule grants the admin `@tag:created-by-<admin>` as a target, which
says nothing about what it may name in a property.

The fixture is the hard part, because a refusal has to be attributable. Qubes already rejects
any `default_dispvm` whose target lacks `template_for_dispvms`, so an untagged qube without
that flag is refused for the wrong reason and the test passes without proving anything. What
is needed is an untagged qube that *is* a disposable template, which no scenario creates and
the admin cannot create without the tag. That puts it with the dom0 setup a tester adds by
hand. The admin also cannot read an untagged qube's properties at all, so the test cannot
check its own fixture from where it runs. `netvm` wants the same test for the same reason.

**Orchestration.** Apply twice, second diff empty. Rename renames rather than recreates.
Removal honours `deleteOnRemoval`, both settings. A changed property reconciles.
`switch --only` leaves the other templates alone. Teardown removes the qubes the scenario
created, by name prefix.

**Configuration.** A nube's built config contains what it declared. Evaluating is not enough:
a config can evaluate cleanly and silently contain nothing.

**Failure.** Break a switch deliberately and assert the nube still boots.

**Out of disk.** A switch that fails because the template's root volume filled up reports a
code of its own rather than the generic nixos-rebuild failure. The same shape as
`oom-switch-reports-oom` and for the same reason: the two are indistinguishable to whoever
reads the failure, while the fixes they call for are not, one of them now being to raise
`volumes.root` in the realm config. No such code exists yet, so this needs one in qixos
core's `protocol.py` alongside `OomKillerError` before there is anything to assert against.

**Sequences.** Several of the above are sequences rather than one pass: apply twice, rename
and check, reboot between two checks, break a switch and expect the failure. Those need the
runner to take a description of what to do rather than doing one hardcoded thing. Deferred
until there is a second sequence to compare against the first. The likely answer is a script
calling `qixos-rebuild` and the runner's own subcommands, generated by nix.

## Not covered

dom0's own state is not reachable from the admin, so anything only visible there stays a
manual check.

## Practices

- watch a test fail before trusting it to pass
- poll for a condition with a deadline; never sleep for a guessed duration
- prefer machine state to log text, which changes for harmless reasons
- read-only tests before mutating ones, and a mutating test says so
- anything genuinely destructive gets its own nube
- one command runs the suite
