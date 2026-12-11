# The ssh key vault. Set `qixosBackup.repoNube`.
{ lib, ... }:
{
  imports = [ ../qubes-split-ssh-server.nix ../backup/client.nix ../blueprints/basic-template ];
  qubesSplitSshServer.enable = lib.mkDefault true;
  qixosBackup.enable = lib.mkDefault true;
}
