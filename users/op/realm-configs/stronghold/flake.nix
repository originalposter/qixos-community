{
  inputs = {
  };
  
  outputs = { ... }:
  let
  suffix = "-nube";
  branch = "unstable";

  # qixosConfigurations describes the qubes part of the qixOS configuration.
  # It contains a set of nix qubes (nubes) clusters. Each cluster contains
  # 1 template and a set of app VMs that depend on that template.
  # Each nube's `properties` describe the VM. Its `nube` is the configuration applied
  # *inside* of the VM: a function from the cluster's `inputs` to NixOS modules, which
  # only the template calls.
  #
  # One definition, instantiated twice below: this machine, and a test copy owned by the
  # test admin. Everything that differs between them is an argument here, so the copy
  # cannot drift from the thing it is a copy of.
  mkStronghold = { prefix, adminName }:
    let
      name = n: "${prefix}${n}${suffix}";

      # Written once, and used both as a qube's name and in the nubes that reach it.
      splitSsh = name "split-ssh";
      backupRepo = name "backup-repo";
      pgp = name "pgp";
      review = name "review";

      # What every cluster's nubes are built from. A cluster adds what only it needs.
      inputs = {
        nixpkgs = "nixpkgs/nixos-26.11";
        qixCore = "git+https://github.com/originalposter/qixos?ref=unstable";
        community = "git+https://github.com/originalposter/qixos-community?ref=${branch}&dir=users/op";
      };
      # The config vault's working tree, read again on every switch.
      live = "git+ssh://config-vault-nube.qube/qixos-community?ref=refs/qixos/live&dir=users/op";
      # This checkout, sent to the template on every switch.
      local = { path = "../.."; };

      # A nube's configuration: one environment, taken from the cluster input `from`, and
      # this realm's own values beside it.
      env = from: environment: values: i: {
        modules = [ i.${from}.nixosModules.modules.environments.${environment} values ];
        specialArgs.inputs = i;
      };
      backedUp = { qixosBackup.repoNube = backupRepo; };
      withVault = backedUp // { qubesSplitSsh.vault = splitSsh; };
    in
    {
      # The qubes tag which signifies the qube is managed by the qixos-rebuild runner
      # recommended is `created-by-<qixos-rebuild runner name>` since this is automatically
      # set by qubes on any qube created by this qube and is unforgeable
      managementTag = "created-by-${adminName}";
      # Name of the template to clone when creating new templates.
      # It is not very important which qube this is since it will run `nixos-rebuild switch`
      # and completely overwrite its own config. However it will keep cached things in /nix/store
      # until those are cleaned up.
      #
      # It is important that it has the `managementTag` attached to it.
      baseTemplate = "${adminName}-base-template";

      # Big nube cluster
      nubeClusters."${prefix}general${suffix}" = {
        inputs = inputs // {
          inherit local;
          home-manager = "github:nix-community/home-manager";
          nixvim = "github:nix-community/nixvim";
          claude-code-third-party = "github:sadjow/claude-code-nix";
        };

        template = {
          properties = {
            label = "black";
            maxmem = 14000;
          };
          volumes.root = "100 Gib";
          nube = i: { modules = [ i.community.nixosModules.modules.profiles.basic-template ]; };
        };

        appVms."${prefix}dev${suffix}" = {
          properties = {
            label = "orange";
            netvm = "sys-mullvad";
          };
          nube = env "community" "dev" withVault;
        };

        appVms."${prefix}dev-llm${suffix}" = {
          properties = {
            label = "orange";
            netvm = "sys-mullvad";
          };
          nube = env "community" "dev-llm" withVault;
        };

        appVms."${prefix}qixos-dev${suffix}" = {
          properties = {
            label = "orange";
            netvm = "sys-mullvad";
          };
          nube = env "community" "qixos-dev" (withVault // {
            qubesSshClient.identityFile = "/home/user/.ssh/qixos-admin-test_ed25519";
            qubesTcpForward.forgejo = { qube = review; port = 3000; };
            qubes.gpgSplitClient.vaultName = pgp;
          });
        };

        appVms."${prefix}browser${suffix}" = {
          properties = {
            label = "yellow";
            netvm = "sys-mullvad";
            maxmem = 24000;
          };
          nube = env "community" "browser" withVault;
        };

        appVms.${review} = {
          properties = {
            label = "gray";
          };
          nube = env "community" "review" withVault;
        };

        appVms."${prefix}browser-dispvm${suffix}" = {
          properties = {
            label = "yellow";
            netvm = "sys-mullvad";
            templateForDispvms = true;
          };
          nube = env "community" "browser" withVault;
        };

        appVms."${prefix}documents${suffix}" = {
          properties = {
            label = "yellow";
            netvm = "none";
          };
          nube = env "local" "documents" backedUp;
        };

        appVms.${backupRepo} = {
          properties = {
            label = "purple";
            netvm = "heavens-gateway-nube";
          };
          nube = env "community" "backup-repo" {
            qubesSplitSsh = { vault = splitSsh; extraVaults = [ "split-ssh-auto-nube" ]; };
            qixosBackupRepo.storage.sshAgent = "/run/split-ssh/split-ssh-auto-nube.sock";
          };
        };

      };

      nubeClusters."${prefix}hidden-template${suffix}" = {
        inputs = inputs // {
          inherit live;
          hidden = "git+ssh://git@github.com/originalposter/nix-confs?ref=master&dir=qix-hidden/nubes/appvms/heavens-gateway";
        };

        template = {
          properties = {
            label = "black";
            maxmem = 14000;
          };

          volumes.root = "40 Gib";

          # `live` and `hidden` are reached over the split-ssh this template's own config
          # sets up, so they are fetched after it has switched.
          usesInputs = [ "community" ];
          nube = env "community" "basic-ssh" { qubesSplitSsh.vault = splitSsh; };
        };

        appVms."${prefix}signal${suffix}" = {
          properties = {
            label = "green";
            netvm = "sys-mullvad";
          };
          nube = env "live" "signal" backedUp;
        };

        appVms."${prefix}matrix${suffix}" = {
          properties = {
            label = "yellow";
            netvm = "sys-mullvad";
          };
          nube = env "live" "matrix" backedUp;
        };

        appVms."${prefix}heavens-gateway${suffix}" = {
          properties = {
            label = "green";
            netvm = "sys-mullvad";
            providesNetwork = true;
          };
          # That repository still holds a nube flake. Its modules are used here as they are.
          nube = i: { modules = i.hidden.qixosAppConfigurations.default.config.modules; };
        };

      };

      # Cluster for handling secrets
      nubeClusters."${prefix}template-secrets${suffix}" = {
        inherit inputs;

        template = {
          properties = {
            label = "black";
            maxmem = 10000;
          };
          nube = i: { modules = [ i.community.nixosModules.modules.profiles.basic-template ]; };
        };

        appVms.${pgp} = {
          properties = {
            label = "purple";
            netvm = "none";
          };
          nube = env "community" "pgp" backedUp;
        };

        appVms.${splitSsh} = {
          properties = {
            label = "purple";
            netvm = "none";
          };
          nube = env "community" "split-ssh" backedUp;
        };

        appVms."${prefix}password${suffix}" = {
          properties = {
            label = "black";
            netvm = "none";
          };
          nube = env "community" "password" backedUp;
        };

        appVms."${prefix}totp${suffix}" = {
          properties = {
            label = "black";
            netvm = "none";
          };
          nube = env "community" "totp" backedUp;
        };

        appVms."${prefix}config-vault${suffix}" = {
          properties = {
            label = "purple";
            netvm = "none";
          };
          nube = env "community" "config-vault" withVault;
        };

      };

      # Small nube cluster with non-free software
      nubeClusters."${prefix}template-discord${suffix}" = {
        inputs = inputs // { home-manager = "github:nix-community/home-manager"; };

        template = {
          properties = {
            label = "red";
            maxmem = 10000;
          };
          nube = i: { modules = [ i.community.nixosModules.modules.profiles.basic-template ]; };
        };

        appVms."${prefix}discord${suffix}" = {
          properties = {
            label = "red";
            netvm = "sys-mullvad";
          };
          nube = env "community" "discord" { };
        };
      };

      # FIXME: Currently does not support qixos-admin managing itself.
      # We'd need custom logic to detect self-management because qubes does not support a qrexec self-reference.
      #standaloneNubes."qixos-admin" = {
      #  properties = {
      #    label = "black";
      #  };

      #  remoteFlake = {
      #    url = "git+https://github.com/originalposter/qixos-community?ref=refs/tags/v0.2.0&dir=users/op/nubes/standalones/qixos-admin";
      #    output = "qixosStandaloneConfigurations.default";
      #  };
      #};

    };
  in {
    qixosConfigurations.stronghold = mkStronghold {
      prefix = "";
      adminName = "qixos-admin";
    };

    qixosConfigurations.test-stronghold = mkStronghold {
      prefix = "test-";
      adminName = "qixos-admin-test";
    };
  };
}
