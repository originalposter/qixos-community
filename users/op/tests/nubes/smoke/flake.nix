{
  description = ''
    Smoke test cluster: the smallest nube the suite can assert against.

    Deliberately minimal. Every package here is one the test has to build and every
    module is one that can break for reasons unrelated to what is under test.
    '';

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";

    opQixCommunity = {
      url = "path:../../..";
    };

    qixCore = {
      url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.3.0";
    };
  };

  outputs = { self, nixpkgs, opQixCommunity, qixCore, ... }:
  let
    # The runner reaches nubes as qixos-admin-test, so this is that qube's key.
    # FIXME: This should not be hard-coded - it should be provisioned somehow
    adminKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOeCCIMMNOjwlQFci5tqlTGJjZV3vnNeZIce2GoiGwkt qixos-admin-test";

    # Enabled here rather than per config, so any smoke test nube can be asked for its tests.
    sharedModules = [
      opQixCommunity.nixosModules.modules.profiles.basic-template
      ../../in-nube
      { qixosTests.enable = true; }
    ];

    sshServer = [
      opQixCommunity.nixosModules.modules.features.qubes-ssh.server
      {
        qubesSshServer = {
          enable = true;
          authorizedKeys = [ adminKey ];
        };
      }
    ];

    # A nube whose configuration is expensive to evaluate and costs nothing to build.
    # Each `environment.etc` entry is a submodule, so the module system evaluates a full
    # fixpoint per entry, and `enable = false` drops every one of them before anything is
    # written. That leaves the evaluator's memory as the only thing that grows.
    evaluationHeavy = entries: qixCore.lib.mkNubeApp {
      modules = sharedModules ++ [
        ({ lib, ... }: {
          environment.etc = builtins.listToAttrs (builtins.genList (i: {
            name = "qixos-oom-filler/${toString i}";
            value = { enable = false; text = toString i; };
          }) entries);
        })
      ];
    };
  in
  {
    # The template runs sshd too, so the runner can read its host keys and check that
    # none of them turned up in an AppVM. Without keys of its own the template gives
    # that test nothing to find.
    #
    # Its unit set is not the AppVMs': it carries the switch machinery and units gated on
    # being a template, so it is worth testing separately.
    qixosTemplateConfigurations.smoke = qixCore.lib.mkNubeTemplate { inherit nixpkgs; } {
      modules = sshServer ++ sharedModules;
    };

    qixosAppConfigurations.smoke = qixCore.lib.mkNubeApp {
      # So the config can be evaluated on its own, which is how a test asserts that
      # it contains what it declared rather than merely that it evaluates.
      directBuild = { inherit nixpkgs; };

      modules = sshServer ++ sharedModules;
    };

    # One nube whose configuration is expensive to evaluate, so a template with too
    # little memory is killed while evaluating it rather than thrashing for ten minutes.
    #
    # One heavy nube rather than many ordinary ones on purpose. A cluster's evaluation
    # cost is the sum of its nubes only while they are evaluated together; a single
    # nube's is irreducible, so this keeps provoking a kill even if nubes are later
    # built one at a time.
    #
    # Sized for about twice what the oom scenario's template can hold, 600 MB pinned and
    # 1 GB of swap, so it still overshoots after a nix release that evaluates leaner.
    # Evaluated on its own with nix 2.35 against nixos-26.11, it takes about 0.7 GB plus
    # 28 MB per 1000 entries, and at 80000 it was killed under a 2.6 GB cgroup cap.
    qixosAppConfigurations.oomHeavy = evaluationHeavy 80000;

    # A nube that cannot be built, so that a switch has one AppVM fail beside healthy ones.
    # An assertion rather than a syntax error so the failure is the AppVM's own
    # evaluation, which is where a broken inner config usually fails, and not something
    # the whole flake would trip over.
    qixosAppConfigurations.broken = qixCore.lib.mkNubeApp {
      modules = sharedModules ++ [
        {
          assertions = [{
            assertion = false;
            message = "this nube is broken on purpose, by the smoke flake's `broken` output";
          }];
        }
      ];
    };

    # The other half: a nube that fits, several of which do not fit together. Evaluated
    # by a nix of its own this one peaks at 1.0 GB, and a template with four of them in
    # one evaluation at 4.2 GB, both measured with nix 2.34 against nixos-unstable. The
    # sequenced cluster in realm-configs/oom sizes its template between the two.
    qixosAppConfigurations.oomModerate = evaluationHeavy 10000;

    # In this flake rather than one of its own so it joins the smoke cluster: an AppVM
    # shares its template's store, and a separate flake would mean a second template to
    # clone and rebuild on every run for no isolation this needs. The tests it carries
    # only touch its own clipboard.
    qixosAppConfigurations.password = qixCore.lib.mkNubeApp {
      directBuild = { inherit nixpkgs; };

      modules = [
        opQixCommunity.nixosModules.modules.features.qix-pw.receiver
        # Both halves in one nube. They are not wired to each other: the menu's tests
        # stand in for qrexec rather than calling across, so this costs a build and
        # saves a second qube.
        opQixCommunity.nixosModules.modules.features.qix-pw.menu
        {
          qixPw.enable = true;
        }
        {
          # Short timers because two of these tests wait out a timeout. The tests read
          # these same options, so they follow whatever is set here.
          #
          # clearSeconds is not as short as it could be. Tests that wait for the handover
          # wait half of it and then have to get their remaining requests in before it
          # expires, and each of those is a fresh process, which this nube is slower at
          # than it looks.
          qixPwReceiver = {
            enable = true;
            pasteTimeoutSeconds = 5;
            clearSeconds = 6;
          };

        }
      ] ++ sshServer ++ sharedModules;
    };

    # The split-gpg backend, whose tests call it from inside itself with the qrexec hop
    # stood in for. Sharing the smoke cluster for the same reason the password nube
    # does: what a second template would buy is isolation these tests do not need.
    #
    # `gnupg` because the tests generate a key and verify a signature with an ordinary
    # gpg, which is a different copy from the pinned one the qrexec services carry.
    # They share only ~/.gnupg, which is all they need to.
    qixosAppConfigurations.gpg = qixCore.lib.mkNubeApp {
      directBuild = { inherit nixpkgs; };

      modules = [
        opQixCommunity.nixosModules.modules.features.qubes-gpg-split.server
        ({ pkgs, ... }: {
          qubes.gpgSplitServer.enable = true;

          environment.systemPackages = [ pkgs.gnupg ];
        })
      ] ++ sshServer ++ sharedModules;
    };

    # The config vault, served to itself. Its tests read back at the daemon's own
    # address, so it needs no client and no ConnectTCP policy.
    qixosAppConfigurations.configVault = qixCore.lib.mkNubeApp {
      modules = [
        opQixCommunity.nixosModules.modules.features.config-vault

        ({ pkgs, config, ... }: {
          # Stands in for the one-time `git init` a real vault gets, with a worktree
          # because editing in place is the point of the vault. The profile
          # deliberately creates no repos, so the suite provides its own fixture, which
          # is what the in-nube tests fetch.
          systemd.services.test-config-vault-repo = {
            description = "Create the suite's repo in the config vault";
            wantedBy = [ "multi-user.target" ];
            after = [ "config-vault-dir.service" ];
            requires = [ "config-vault-dir.service" ];
            path = [ pkgs.git ];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              User = config.services.qubes.core.username;
            };
            script =
              let
                repo = "/home/${config.services.qubes.core.username}/config-vault/qixos-community";
              in
              ''
                [ -e ${repo} ] && exit 0
                git init -q -b master ${repo}
                cd ${repo}
                echo "this repo is the suite's fixture" > fixture.txt
                echo "committed" > live.txt
                git add .
                git -c user.name=suite -c user.email=suite@qixos.invalid commit -q -m "fixture"
              '';
          };
        })

        # sshServer because the suite reaches in-nube tests over ssh, not because the
        # vault needs one: its own two halves are qrexec services.
      ] ++ sshServer ++ sharedModules;
    };

    # Two of these are created from the realm config, and the ssh host key tests use
    # them as a pair: one is rebooted to see whether it keeps its keys, and the two are
    # compared against each other and against their template. Nothing but sshd, so a
    # failure is about host keys and not about whatever else a nube was carrying.
    #
    # Their own cluster is not worth the second template build. They share the smoke
    # template, which is the arrangement under test anyway: a shared root volume is
    # exactly where an inherited host key would come from.
    qixosAppConfigurations.sshIdentity = qixCore.lib.mkNubeApp {
      directBuild = { inherit nixpkgs; };

      modules = sshServer ++ sharedModules;
    };

    # Backups, with this nube as its own repo nube. restic reaches the repo service by
    # running it directly, as the caller qrexec would name, so only the qrexec hop
    # itself is not under test. The key tool rides along, though in a real fleet it
    # lives in the password nube only.
    qixosAppConfigurations.backup = qixCore.lib.mkNubeApp {
      directBuild = { inherit nixpkgs; };

      modules = [
        opQixCommunity.nixosModules.modules.features.backup.client
        opQixCommunity.nixosModules.modules.features.backup.repo
        opQixCommunity.nixosModules.modules.features.backup.key
        ({ pkgs, config, ... }: {
          qixosBackup.enable = true;
          qixosBackupRepo.enable = true;
          qixosBackupKey.enable = true;

          qixosBackup.repoNube = "test-smoke-backup";
          # Not the default path, so the tests show the option is the one in use.
          qixosBackupRepo.storage.path = "/home/${config.services.qubes.core.username}/qixos-backup-test-repos";
          # The backup unit runs as root and qrexec runs the service as the user.
          qixosBackup.connect = pkgs.writeShellScript "qixos-backup-connect-test" ''
            exec ${pkgs.util-linux}/bin/runuser -u ${config.services.qubes.core.username} -- \
              ${pkgs.coreutils}/bin/env QREXEC_REMOTE_DOMAIN=test-smoke-backup ${config.qixosBackupRepo.service}
          '';
        })
      ] ++ sshServer ++ sharedModules;
    };

    nixosConfigurations.template = self.qixosTemplateConfigurations.smoke.nixosConfigurations.default;
    nixosConfigurations.smoke = self.qixosAppConfigurations.smoke.nixosConfigurations.default;
    nixosConfigurations.password = self.qixosAppConfigurations.password.nixosConfigurations.default;
    nixosConfigurations.ssh-identity = self.qixosAppConfigurations.sshIdentity.nixosConfigurations.default;
    nixosConfigurations.gpg = self.qixosAppConfigurations.gpg.nixosConfigurations.default;
    nixosConfigurations.backup = self.qixosAppConfigurations.backup.nixosConfigurations.default;
  };
}
