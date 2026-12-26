{
  description = ''
    QixOS management qube
    '';

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";

    opQixCommunity = {
      url = "path:../../../";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    qixCore = {
      url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.3.0";
    };
  };

  outputs = { self, nixpkgs, qixCore, opQixCommunity, ... }:
  {

    qixosStandaloneConfigurations.default = qixCore.lib.mkNubeStandalone { inherit nixpkgs; } {
      modules = [
        opQixCommunity.nixosModules.modules.environments.qixos-admin
        { qubesSplitSsh.vault = "split-ssh-nube"; }
      ];
      specialArgs.inputs = { inherit qixCore; };
    };

    nixosConfigurations.default = self.qixosStandaloneConfigurations.default.nixosConfigurations.default;
  };
}
