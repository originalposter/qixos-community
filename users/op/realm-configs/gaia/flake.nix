{
  inputs = {
  };
  
  outputs = { ... }:
  let
    prefix = "";
    suffix = "-nube";
    branch = "unstable";

    # Written once, and used both as a qube's name and in the nubes that reach it.
    splitSsh = "${prefix}split-ssh${suffix}";
    # This realm has no backup repo nube of its own.
    backedUp = { qixosBackup.repoNube = "backup-repo-nube"; };
    withVault = backedUp // { qubesSplitSsh.vault = splitSsh; };

    # What every cluster's nubes are built from. A cluster adds what only it needs.
    inputs = {
      nixpkgs = "nixpkgs/nixos-26.11";
      qixCore = "git+https://github.com/originalposter/qixos?ref=unstable";
      community = "git+https://github.com/originalposter/qixos-community?ref=${branch}&dir=users/op";
    };
    # This checkout, sent to the template on every switch.
    local = { path = "../.."; };

    # A nube's configuration: one environment, taken from the cluster input `from`, and
    # this realm's own values beside it.
    env = from: environment: values: i: {
      modules = [ i.${from}.nixosModules.modules.environments.${environment} values ];
      specialArgs.inputs = i;
    };
  in {
    # qixosConfigurations describes the qubes part of the qixOS configuration.
    # It contains a set of nix qubes (nubes) clusters. Each cluster contains
    # 1 template and a set of app VMs that depend on that template.
    # Each nube's `properties` describe the VM. Its `nube` is the configuration applied
    # *inside* of the VM: a function from the cluster's `inputs` to NixOS modules, which
    # only the template calls.
    qixosConfigurations.gaia = {
      # The qubes tag which signifies the qube is managed by the qixos-rebuild runner
      # recommended is `created-by-<qixos-rebuild runner name>` since this is automatically
      # set by qubes on any qube created by this qube and is unforgeable
      managementTag = "created-by-qixos-admin";
      # Name of the template to clone when creating new templates.
      # It is not very important which qube this is since it will run `nixos-rebuild switch`
      # and completely overwrite its own config. However it will keep cached things in /nix/store
      # until those are cleaned up.
      #
      # It is important that it has the `managementTag` attached to it.
      baseTemplate = "qixos-admin-base-template";

      # Big nube cluster
      nubeClusters."${prefix}general${suffix}" = {
        inputs = inputs // { home-manager = "github:nix-community/home-manager"; nixvim = "github:nix-community/nixvim"; };

        template = {
          properties = {
            label = "black";
          };
          nube = i: { modules = [ i.community.nixosModules.modules.profiles.basic-template ]; };
        };

        appVms."${prefix}dev${suffix}" = {
          properties = {
            label = "orange";
            netvm = "sys-net";
          };

          nube = env "community" "dev" withVault;
        };

        appVms."${prefix}signal${suffix}" = {
          properties = {
            label = "green";
            netvm = "sys-net";
          };

          nube = env "community" "signal" backedUp;
        };

        appVms."${prefix}browser${suffix}" = {
          properties = {
            label = "orange";
            netvm = "sys-net";
          };

          nube = env "community" "browser" withVault;
        };
      };

      nubeClusters."${prefix}template-secrets${suffix}" = {
        inputs = inputs // { inherit local; };

        template = {
          properties = {
            label = "black";
          };

          nube = i: { modules = [ i.community.nixosModules.modules.profiles.basic-template ]; };
        };

        appVms."${prefix}password${suffix}" = {
          properties = {
            label = "purple";
            netvm = "none";
          };

          nube = env "local" "password" backedUp;
        };

        appVms."${prefix}pgp${suffix}" = {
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

      };

      # Small nube cluster with non-free software
      nubeClusters."${prefix}unfree-software-template${suffix}" = {
        inputs = inputs // { home-manager = "github:nix-community/home-manager"; };

        template = {
          properties = {
            label = "red";
          };
          nube = i: { modules = [ i.community.nixosModules.modules.profiles.basic-template ]; };
        };

        appVms."${prefix}discord${suffix}" = {
          properties = {
            label = "red";
            netvm = "sys-net";
          };

          nube = env "community" "discord" { };
        };
      };

      standaloneNubes."${prefix}test-standalone${suffix}" = {
        inputs = inputs // { inherit local; };

        properties = {
          label = "blue";
          netvm = "sys-net";
        };
        nube = env "local" "test-template" { };
      };

      nubeClusters."${prefix}template-test${suffix}" = {
        inputs = inputs // { inherit local; home-manager = "github:nix-community/home-manager"; };

        template = {
          properties = {
            label = "red";
          };

          nube = env "local" "test-template" { };
        };

        appVms."${prefix}test${suffix}" = {
          properties = {
            label = "red";
            netvm = "sys-net";
          };

          nube = env "local" "test" { qubesSplitSsh.vault = splitSsh; };
        };
      };

      # FIXME: Currently does not support qixos-admin managing itself.
      # We'd need custom logic to detect self-management because qubes does not support a qrexec self-reference.
      #standaloneNubes."qixos-admin" = {
      #  properties = {
      #    label = "black";
      #    netvm = "sys-net";
      #  };

      #  remoteFlake = {
      #    url = "git+https://github.com/originalposter/qixos-community?ref=refs/tags/v0.2.0&dir=users/op/nubes/standalones/qixos-admin";
      #    output = "qixosStandaloneConfigurations.default";
      #  };
      #};

    };
  };
}
