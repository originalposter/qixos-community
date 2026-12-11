# The ssh key vault. Keys in ~/.ssh/keys ask before every use. Keys in ~/.ssh/auto-keys
# sign without asking for whoever dom0 policy lets call qubes.SshAgent on this nube, so
# keep only keys meant for unattended clients there. Set `qixosBackup.repoNube`.
{ lib, config, ... }:
{
  imports = [ ../features/qubes-split-ssh-server.nix ../features/backup/client.nix ../profiles/basic-template ];
  qubesSplitSshServer = {
    enable = lib.mkDefault true;
    autoKeyDirs = lib.mkDefault [ "/home/${config.services.qubes.core.username}/.ssh/auto-keys" ];
  };
  qixosBackup.enable = lib.mkDefault true;
}
