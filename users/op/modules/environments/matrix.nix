# Matrix clients. Set `qixosBackup.repoNube`.
{ lib, pkgs, ... }:
{
  imports = [ ../features/qix-pw/receiver.nix ../features/backup/client.nix ../blueprints/basic-template ];
  environment.systemPackages = with pkgs; [ xdg-utils element-desktop iamb brave ];
  xdg.mime.defaultApplications = {
    "text/html" = lib.mkDefault "brave-browser.desktop";
    "x-scheme-handler/http" = lib.mkDefault "brave-browser.desktop";
    "x-scheme-handler/https" = lib.mkDefault "brave-browser.desktop";
    "x-scheme-handler/io.element.desktop" = lib.mkDefault "element-desktop.desktop";
  };
  qixPwReceiver.enable = lib.mkDefault true;
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
