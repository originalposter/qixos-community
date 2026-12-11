# Documents. Set `qixosBackup.repoNube`.
# TODO: Fill this with more useful documents management stuff
{ lib, ... }:
{
  imports = [ ../features/backup/client.nix ../profiles/basic-template ];
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
