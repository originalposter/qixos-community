{
  inputs = {
  };
  
  outputs = { ... }:
  let
    prefix = "";
    suffix = "-nube";
    branch = "refs/tags/v0.3.0";
    adminName = "qixos-admin";
    # What every cluster's nubes are built from. A cluster adds what only it needs.
    inputs = {
      nixpkgs = "nixpkgs/nixos-26.11";
      qixCore = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.3.0";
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
