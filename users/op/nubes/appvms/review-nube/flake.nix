{
  description = ''
    review-nube: Forgejo. See modules/blueprints/forgejo.nix.
  '';

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    opQixCommunity = {
      url = "path:../../../";
    };

    qixCore = {
      url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.2.0";
    };
  };

  outputs = { self, home-manager, nixvim, opQixCommunity, qixCore, ... }:
  {
    qixosAppConfigurations.default = qixCore.lib.mkNubeApp {
      modules = [
        opQixCommunity.nixosModules.modules.environments.review-nube
        {
          qubesSplitSsh.vault = "split-ssh-nube";
          qixosBackup.repoNube = "backup-repo-nube";
        }
      ];
      specialArgs.inputs = { inherit home-manager nixvim; };
    };
  };
}
