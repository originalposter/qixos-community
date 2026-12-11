# Signal. Set `qixosBackup.repoNube`.
{ lib, pkgs, ... }:
{
  imports = [ ../features/backup/client.nix ../profiles/basic-template ];
  environment.systemPackages = with pkgs; [ signal-desktop ];
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
