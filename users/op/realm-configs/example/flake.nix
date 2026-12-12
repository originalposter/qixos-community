{
  inputs = {
  };
  
  outputs = { ... }:
  let
    # I like to use prefix and suffixes in my nube naming because it lets me easily copy a config for testing and quickly avoid all name clashes.
    prefix = "";
    # The -nube suffix lets me avoid confusion with regular non-QixOS qubes.
    suffix = "-nube";

    # The flake inputs the nubes are built from. `community` holds the environments the
    # AppVMs use. `local` is this checkout, sent to the template on every switch, so an
    # edit to it shows up without a push.
    inputs = {
      nixpkgs = "nixpkgs/nixos-26.11";
      qixCore = "git+https://github.com/originalposter/qixos?ref=unstable";
      community = "git+https://github.com/originalposter/qixos-community?ref=unstable&dir=users/op";
      local = { path = "../.."; };
    };

    # The environments name no other nube, so the nubes they reach are named here.
    names = { qubesSplitSsh.vault = "split-ssh-nube"; qixosBackup.repoNube = "backup-repo-nube"; };

    # I like to have a qixos-admin-test for testing things before I deploy them to my real system.
    # It is nice to be able to just change this one variable.
    adminName = "qixos-admin";
  in {
    # qixosConfigurations describes the qubes part of the qixOS configuration.
    # It contains a set of nix qubes (nubes) clusters. Each cluster contains
    # 1 template and a set of app VMs that depend on that template.
    # Each nube's `properties` describe the VM. Its `nube` is the configuration applied
    # *inside* of the VM: a function from the cluster's `inputs` to NixOS modules, which
    # only the template calls.
    qixosConfigurations.example = {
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

      # In this config we just have 1 template which these nubes share.
      nubeClusters."${prefix}shared-template${suffix}" = {
        inherit inputs;

        template = {
          properties = {
            label = "black";
          };
          # The template's configuration: a function from the cluster's inputs to NixOS modules.
          nube = i: { modules = [ i.local.nixosModules.modules.profiles.basic-template ]; };

          deleteOnRemoval = true;
        };

        appVms."${prefix}browser${suffix}" = {
          properties = {
            label = "green";
          };

          nube = i: { modules = [ i.community.nixosModules.modules.environments.browser names ]; };

          # Switching to a config which does not contain a "${prefix}browser${suffix}" nube we will delete this nube.
          deleteOnRemoval = true;
        };

        appVms."${prefix}documents${suffix}" = {
          properties = {
            label = "blue";
          };

          nube = i: { modules = [ i.community.nixosModules.modules.environments.documents names ]; };
          deleteOnRemoval = false;
        };

      };

    };
  };
}
