{
  description = ''
    TOTP-nube
    Time-based One Time Password

    Nube configuration that sets up a TOTP authenticator based on pass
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
        opQixCommunity.nixosModules.modules.environments.totp
        { qixosBackup.repoNube = "backup-repo-nube"; }
      ];
    };
  };
}
