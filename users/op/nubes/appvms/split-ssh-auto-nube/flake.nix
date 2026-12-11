{
  description = ''
     split-ssh-auto-nube: a split-ssh vault holding only keys in ~/.ssh/auto-keys, for clients
     that run unattended, such as the backup repo nube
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
        opQixCommunity.nixosModules.modules.environments.split-ssh
        { qixosBackup.repoNube = "backup-repo-nube"; }
      ];
    };
  };
}
