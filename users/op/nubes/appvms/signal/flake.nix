{
  description = ''
    general nube cluster
    '';

  inputs = {
    opQixCommunity = {
      url = "path:../../../";
    };

    qixCore = {
      url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.2.0";
    };
  };

  outputs = { self, opQixCommunity, qixCore, ... }:
  {
    qixosAppConfigurations.default = qixCore.lib.mkNubeApp {
      modules = [
        opQixCommunity.nixosModules.modules.environments.signal
        { qixosBackup.repoNube = "backup-repo-nube"; }
      ];
    };

    nixosConfigurations.default = self.qixosAppConfigurations.signal-nube.nixosConfigurations.default;
  };
}
