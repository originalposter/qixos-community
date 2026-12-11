{
  description = ''
    config-vault-nube: serves qixos-community to other nubes. See
    modules/blueprints/config-vault.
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
        opQixCommunity.nixosModules.modules.environments.config-vault
        {
          qubesSplitSsh.vault = "split-ssh-nube";
          qixosBackup.repoNube = "backup-repo-nube";
        }
      ];
    };
  };
}
