# Web browsing. Set `qubesSplitSsh.vault` and `qixosBackup.repoNube`.
{ lib, pkgs, ... }:
{
  imports = [
    ../qubes-split-ssh-client.nix
    ../qix-pw/receiver.nix
    ../backup/client.nix
    ../blueprints/basic-template
  ];
  environment.systemPackages = with pkgs; [ brave ];
  programs.firefox.enable = true;
  qubesSplitSsh.enable = lib.mkDefault true;
  qixPwReceiver.enable = lib.mkDefault true;
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
