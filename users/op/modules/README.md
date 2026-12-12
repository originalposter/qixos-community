The modules here come in three levels.

- `features/`: one feature each.
- `profiles/`: opinionated combinations of features.
- `environments/`: a whole nube's configuration. `nubes/` has a flake around each.

An environment sets no qube properties and names no other nube. Its header says which
options to set and which flake inputs it reads from `specialArgs.inputs`. They have to
come through `specialArgs`, since `imports` reads them. In a realm config:

    nube = i: {
      modules = [
        i.community.nixosModules.modules.environments.dev
        { qubesSplitSsh.vault = "split-ssh-nube"; qixosBackup.repoNube = "backup-repo-nube"; }
      ];
      specialArgs.inputs = i;
    };

The `features/qubes-gpg-split` directory contains code I took from the nixos qubes template made by
github user evq.
