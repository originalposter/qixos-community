# The ssh key vault. Set `qixosBackup.repoNube`.
{ lib, ... }:
{
  imports = [ ../features/qubes-split-ssh-server.nix ../features/backup/client.nix ../blueprints/basic-template ];
  qubesSplitSshServer.enable = lib.mkDefault true;
  qixosBackup.enable = lib.mkDefault true;
}
