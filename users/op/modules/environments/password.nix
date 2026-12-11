# Password vault. See ../blueprints/password. Set `qixosBackup.repoNube`.
{ lib, ... }:
{
  imports = [ ../blueprints/password ../features/backup/client.nix ../blueprints/basic-template ];
  qixosBackup.enable = lib.mkDefault true;
}
