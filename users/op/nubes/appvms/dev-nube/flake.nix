{
  description = ''
    development nube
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
        (opQixCommunity.nixosModules.modules.blueprints.dev-nube {
          inherit home-manager nixvim opQixCommunity;
        })
        opQixCommunity.nixosModules.modules.blueprints.dev-lsp

        opQixCommunity.nixosModules.modules.backup.client
        { qixosBackup = { enable = true; repoNube = "backup-repo-nube"; automatic = true; }; }

        opQixCommunity.nixosModules.modules.blueprints.basic-template
      ];
    };
  };
}
