# Web browsing. Set `qubesSplitSsh.vault` and `qixosBackup.repoNube`.
{ lib, pkgs, ... }:
{
  imports = [
    ../features/qubes-split-ssh-client.nix
    ../features/qix-pw/receiver.nix
    ../features/backup/client.nix
    ../blueprints/basic-template
  ];
  environment.systemPackages = with pkgs; [ brave ];
  programs.firefox.enable = lib.mkDefault true;
  qubesSplitSsh.enable = lib.mkDefault true;
  qixPwReceiver.enable = lib.mkDefault true;
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
