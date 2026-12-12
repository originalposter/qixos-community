# Password vault. See ../profiles/password. Set `qixosBackup.repoNube`.
{ lib, ... }:
{
  imports = [ ../profiles/password ../features/backup/client.nix ../profiles/basic-template ];
  qixosBackup.enable = lib.mkDefault true;
}
