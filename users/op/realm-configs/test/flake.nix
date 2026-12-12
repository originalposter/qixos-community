{
  inputs = {
  };
  
  outputs = { ... }:
  let
    prefix = "";
    suffix = "-nube";
    branch = "unstable";
    adminName = "qixos-admin";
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
    qixosConfigurations.testy = {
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

      nubeClusters."${prefix}template-test${suffix}" = {
        inputs = inputs // { inherit local; home-manager = "github:nix-community/home-manager"; };

        template = {
          properties = {
            label = "red";
          };
          nube = env "local" "test-template" { };
          deleteOnRemoval = true;
        };

        appVms."${prefix}test${suffix}" = {
          properties = {
            label = "red";
            netvm = "sys-net";
          };
          nube = env "local" "test" { qubesSplitSsh.vault = "split-ssh-nube"; };
          deleteOnRemoval = true;
        };

        appVms."${prefix}test-remote${suffix}" = {
          properties = {
            label = "red";
            netvm = "sys-net";
          };
          nube = env "community" "test" { qubesSplitSsh.vault = "split-ssh-nube"; };
          deleteOnRemoval = true;
        };

        appVms."${prefix}discord${suffix}" = {
          properties = {
            label = "red";
            netvm = "sys-net";
          };

          nube = env "community" "discord" { };
          deleteOnRemoval = true;
        };

      };

    };
  };
}
