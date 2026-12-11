The modules here come in three levels.

- `modules/*.nix`, `backup/`, `qix-pw/`, `evq/`: one feature each, off until enabled.
- `modules/blueprints/`: opinionated combinations of features.
- `modules/environments/`: a whole nube's configuration. `nubes/` has a flake around each.

An environment sets no qube properties and names no other nube. Its header says which
options to set and which flake inputs it reads from `specialArgs.inputs`. They have to
come through `specialArgs`, since `imports` reads them. In a realm config:

    nube = i: {
      modules = [
        i.community.nixosModules.modules.environments.dev-nube
        { qubesSplitSsh.vault = "split-ssh-nube"; qixosBackup.repoNube = "backup-repo-nube"; }
      ];
      specialArgs.inputs = i;
    };
