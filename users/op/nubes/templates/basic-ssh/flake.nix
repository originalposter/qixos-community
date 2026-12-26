{
  description = ''
    basic nube template
    '';

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";

    opQixCommunity = {
      url = "path:../../../";
    };

    qixCore = {
      url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.3.0";
    };
  };

  outputs = { self, nixpkgs, opQixCommunity, qixCore, ... }:
  {
    qixosTemplateConfigurations.default = qixCore.lib.mkNubeTemplate { inherit nixpkgs; } {
      modules = [
        opQixCommunity.nixosModules.modules.environments.basic-ssh
        { qubesSplitSsh.vault = "split-ssh-nube"; }
      ];
    };

    nixosConfigurations.default = self.qixosTemplateConfigurations.default.nixosConfigurations.default;

  };
}
