{
  description = ''
    Test nube cluster
  '';

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    opQixCommunity = {
      url = "path:../../../";
    };

    qixCore = {
      url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.2.0";
    };
  };

  outputs = { self, nixpkgs, home-manager, opQixCommunity, qixCore, ... }:
  {
    qixosTemplateConfigurations.test = qixCore.lib.mkNubeTemplate { inherit nixpkgs; } {
      modules = [ opQixCommunity.nixosModules.modules.environments.test-template ];
    };

    qixosAppConfigurations.test = qixCore.lib.mkNubeApp {
      modules = [
        opQixCommunity.nixosModules.modules.environments.test
        { qubesSplitSsh.vault = "split-ssh-nube"; }
      ];
      specialArgs.inputs = { inherit home-manager; };
    };

    nixosConfigurations.template = self.qixosTemplateConfigurations.test.nixosConfigurations.default;
  };
}
