# Changelog

## Unreleased

### The dev-nube profile sets no git identity
`profiles.dev-nube` no longer sets git's `user.name` and `user.email`, so a nube on
`environments.dev`, `dev-llm`, `qixos-dev` or `review` cannot commit until its config sets
an identity. Set it beside the environment:

    home-manager.users.user.programs.git.settings.user = { name = "..."; email = "..."; };

### Realm configs drop the base template and the tag
Every realm config here drops `managementTag` and `baseTemplate`, which `qixos-rebuild` no
longer takes. None of them names the seed template, so each expects it to be called
`<admin>-seed-template`. They need an admin on a `qixCore` that knows `seedTemplate`.

An install whose seed template is still `<admin>-base-template` has the admin make the new
one, in two applies:

1. Add these to the realm config and run `qixos-rebuild apply --no-switch`. The family's
   config is a placeholder that is never built.

       seedTemplate.name = "<admin>-base-template";
       nubeFamilies."<admin>-seed-template" = {
         template = { properties.label = "black"; remoteFlake = { url = "github:example/unused"; output = "unused"; }; };
         appVms = { };
       };

2. Remove both again and apply.

Do not rename the qube in dom0, since the clone that a rename makes loses the
`created-by-<admin>` tag.

### The realm configs configure their nubes inline
`realm-configs/example`, `gaia`, `stronghold` and `test` no longer point each nube at a nube
flake. Each cluster lists its `inputs`, and each nube has a `nube` function that returns an
environment from one of them and the realm's own values. A name such as the split-ssh
vault's is written once in the realm config and used both for the qube and in the nubes
that reach it. The flakes under `nubes/` remain for flake-built clusters.

A template takes an inline cluster only once it runs a qixos core that has inline nube
configs, so switch it to such a core from its flake first.

The old test nube has environments too, `environments.test` and `environments.test-template`.

### Nube configs are modules under `modules/environments`
Each nube's configuration is now one module, `modules.environments.<name>`, which an
inline nube can list directly. The nube flakes remain and wrap their environment. An
environment names no other nube: set `qixosBackup.repoNube`, `qubesSplitSsh.vault` and the
like beside it, as the nube flakes do.

`profiles.dev-nube`, `profiles.llm-tools` and `profiles.qixos-admin` are plain
modules now and are no longer called with flake inputs. A nube using them passes the
inputs in `specialArgs.inputs`, under these names: `home-manager` and `nixvim` for
`dev-nube`, `claude-code-third-party` for `llm-tools`, `qixCore` for `qixos-admin`. For an
inline nube whose cluster inputs have those names, that is `specialArgs.inputs = i`.
`profiles.dev-nube` no longer defaults `qubesSplitSsh.vault` to `split-ssh-nube`.

The modules that were directly under `modules/` moved to `modules/features/`, so
`modules.backup.client` is now `modules.features.backup.client`, and likewise for
`qix-pw`. `config-vault`, `forgejo` and `mullvad-netvm` moved there too, out of what was
`blueprints`, and are now `features.<name>`.

The split-ssh vault serves both kinds of key: those in `~/.ssh/keys` ask before every
use and those in `~/.ssh/auto-keys` sign without asking. `environments.split-ssh-auto` is
gone and `split-ssh-auto-nube` uses `environments.split-ssh`.

`modules/blueprints` is now `modules/profiles`, so `modules.blueprints.<name>` is
`modules.profiles.<name>`. The entries below use the new name.

`outer-configs/` is now `realm-configs/`, here and under `tests/`, and the flake exports
them as `nixosModules.realm-configs`. A `--flake ./users/op/outer-configs/<name>` becomes
`--flake ./users/op/realm-configs/<name>`.

The flake's `nixosModules.modules` are paths to the modules instead of the imported files.

### Bump nixpkgs and pin to 26.11 from unstable
All nube configs bump their nixpkgs flake.lock and re-pin to follow nixpkgs version 26.11.

### All nube config outputs are called default instead of having various different names
Most nube configs named their outputs `default` but some had various custom names.
We changed these to use `default` instead. This breaks realm configs if they use the old outputs.

### The config vault re-locks its flakes for `qixos-rebuild relock`
`features.config-vault` serves `qixos.RelockConfigVault`, which `qixos-rebuild relock`
on the admin calls to re-lock the vault's flakes that nubes build from `refs/qixos/live`.
The locks are fetched in a disposable and written into the worktree, uncommitted, so a push
to the branch the vault has checked out is refused until they are committed or discarded
there, as it is for any edit made in the vault. It needs the vault on a `qixCore` with
`qixos-relock-tree`, and the two dom0 lines in the header of
`modules/features/config-vault/default.nix`.

### Alacritty replaces st in the basic template
`profiles.basic-template` installs alacritty instead of the patched st it built. The
system-wide config, `/etc/xdg/alacritty/alacritty.toml`, keeps st's look and closes two
things st left open: programs in the terminal cannot reach the clipboard through OSC 52
escape sequences, and URL-looking text is no longer offered for opening with xdg-open. A
`~/.config/alacritty/alacritty.toml` replaces that file entirely, so a personal config
should start from a copy of it. Ctrl-Shift-C and Ctrl-Shift-V copy and paste as before.
TERM is now `alacritty`; a remote host without that terminfo wants `TERM=xterm-256color`
on the ssh command line. The `modules.st` module is gone.

### A Mullvad netvm
`features.mullvad-netvm` makes a nube with `providesNetwork = true` a netvm that sends
the qubes behind it through Mullvad, using the Mullvad app's daemon. Log in once, with
`mullvad account login` or the GUI; the login and settings are kept in
`/rw/qixos/mullvad-vpn`. Downstream qubes get nothing while the tunnel is down, whatever
the app's lockdown setting, and their DNS goes to Mullvad's resolver in the tunnel. A DNS
server chosen in the app is not used for them: their lookups fail instead. The app's local
network sharing does not reach them either. A downstream whose `qvm-firewall` drops by
default and allows DNS by the `dns` special target needs Mullvad's resolver allowed by
address instead: `qvm-firewall <qube> add --before 0 accept dsthost=10.64.0.1`.
`nubes/appvms/sys-mullvad` is one, with the GUI.

### Split-ssh: more than one vault, and keys that sign without asking
A split-ssh client takes its default vault as `qubesSplitSsh.vault`, renamed from
`vaultName`, and further vaults as the list `qubesSplitSsh.extraVaults`. Each vault's
socket is `/run/split-ssh/<vault>.sock`, and SSH_AUTH_SOCK names the default's; an extra
vault is used only by what is pointed at its socket. A vault's `keyDirs` ask before every
use, as all keys did, and its `autoKeyDirs`, empty unless set, sign without asking.
`qixosBackupRepo.storage.sshAgent` points a repo nube's sftp logins at one of those
sockets, so its backups can sign with a vault of their own while ssh by hand there still
asks the default.

### Backups of a nube's private volume
`features.backup.client` backs up all of `/rw`, or the directories in `qixosBackup.paths`, with
restic, when `sudo qixos-backup-restic` is run or, with `qixosBackup.automatic`, every six
hours from boot, to a repo nube running `features.backup.repo`, over the qrexec service
`qixos.ResticBackup`, so nubes without a netvm are covered too. The repo nube keeps each
nube's repository apart by its qrexec name, append-only, in its own private volume by
default, or on a server given in nix as rclone settings (`storage.settings`), with secrets
in a file. An sftp server's host key is trusted on first use and checked from then on.
`nubes/appvms/backup-repo` is a repo nube ready to deploy. The nubes in `nubes/appvms`
that keep anything worth keeping back up to it: browser, config-vault, dev-llm-nube,
dev-nube, documents, matrix, password-nube, pgp-nube, qixos-dev, review-nube, signal,
split-ssh-nube and totp. All but the vaults, password-nube, pgp-nube, split-ssh-nube and
totp, back up on the timer; the vaults back up when `sudo qixos-backup-restic` is run in
them. Each needs its password in `/rw/qixos/backup/env` and `sudo qixos-restore` run once
before it can back up. `features.backup.key` puts `qixos-backup-key` in the password nube, which
derives every nube's password from one passphrase. The header of `modules/features/backup/repo.nix`
has the dom0 policy line. A nube does not back up until `sudo qixos-restore` has run in
it, including a nube that has nothing to restore yet; `sudo qixos-restore --new` does the
same, and refuses a repository that already has snapshots. A restore keeps files that
changed since the backup and names them; `--overwrite` replaces them instead.

### A config vault serving git repos to other nubes
`features.config-vault` serves the repos under `~/config-vault` over the
`qixos.ReadConfigVault` qrexec service, which takes the repository as its service
argument. It creates none, so make them yourself:

    git init ~/config-vault/qixos-community        # a worktree to edit in
    git init --bare ~/config-vault/other.git       # or bare, if nobody edits here

A repo with a worktree can be edited in place with no git knowledge at all:
`refs/qixos/live` carries whatever is on disk, snapshotted when a template fetches, so a
nube can build an edit nobody committed. Commit instead and the branch is a normal
auditable history. Both refs exist; the nube's `remoteFlake.url` picks.

`profiles.basic-template` routes `git+ssh://<qube>.qube/<repo>` through the service, so a
`remoteFlake` can be
`git+ssh://config-vault-nube.qube/qixos-community?ref=refs/qixos/live&dir=...`. No key
and no secret: for a `.qube` host git's ssh command runs qrexec instead of ssh.

Pushes come over the `qixos.WriteConfigVault` service, which also takes the repository
as its argument. There is no sshd on the vault and no key: the calling qube is the
principal and the dom0 line is the whole of the authority, so what a pusher may do is
readable in the policy file. Write `ask` instead of `allow` for a prompt on every push.
A push to a branch the vault has checked out lands only when the vault's worktree is
clean, and says which files are in the way when it is not.

The dom0 policy, with the repository as the argument so a reader is granted the repos it
needs rather than the vault entire:

    qixos.ReadConfigVault  +qixos-community @tag:created-by-qixos-admin config-vault-nube allow
    qixos.WriteConfigVault +qixos-community review-nube                 config-vault-nube ask

`*` in place of `+qixos-community` covers every repository in the vault.

### Language servers and LLM agents are separate from the dev-nube profile
Import `profiles.dev-lsp` and `profiles.llm-tools` beside it; the agents' nube is now
`nubes/appvms/dev-llm-nube`. Adds Haskell, OCaml, Idris, Lean and Zig, and the agents
herdr, paseo, pi, opencode and oh-my-pi. A template building a dev nube with both needs
`volumes.root` above the 30 GiB default.

## v0.2.0

### A test suite for QixOS itself
Built a test suite that can be found in `users/op/tests/`.
The test suite is supposed to run inside of a separate `qixos-admin-test` VM which
creates its own test realm. It supports various types of tests such as ones that need
admin APIs for creating, deleting or changing VMs as well as tests that run inside of
a nube.

Supports an API for modules to define their own tests that easily and automatically get
run by the test suite.


### split-gpg backend module
A module that serves a GPG private key to other nubes over qrexec, so a key can live in one
nube and be used from the rest without leaving it.


### Password manager nube
`qix-pw` is a qix specific password manager. It works by using `pass`, `rofi` and `qrexec`
to let users choose a password and send it to the desired nube and have it enter the clipboard.


### split-ssh nube
Add the split ssh module which allows nube A to temporarily use ssh keys stored in nube B


### Templates reach github and gitlab over update proxy
The `basic-template` blueprint configures templates to reach github and gitlab ssh endpoints through
the qubes update proxy.


### Remove home-manager as a first class citizen in nube configuration format
Home-manager used to be a top level attribute in the nube configuration format for each nube.
We de-privilege home-manager and point users to the nixos home-manager module instead.


### The repository moved to GitHub
References to codeberg.org now name github.com. The Codeberg repo is deprecated.
