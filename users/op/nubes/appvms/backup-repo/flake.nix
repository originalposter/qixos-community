{
  description = ''
    backup-repo-nube: holds other nubes' restic repositories. See modules/features/backup/repo.nix.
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
        opQixCommunity.nixosModules.modules.environments.backup-repo
        {
          qubesSplitSsh = { vault = "split-ssh-nube"; extraVaults = [ "split-ssh-auto-nube" ]; };
          qixosBackupRepo.storage.sshAgent = "/run/split-ssh/split-ssh-auto-nube.sock";
        }
      ];
    };
  };
}
