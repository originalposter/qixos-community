# Matrix clients. Set `qixosBackup.repoNube`.
{ lib, pkgs, ... }:
{
  imports = [ ../features/qix-pw/receiver.nix ../features/backup/client.nix ../blueprints/basic-template ];
  environment.systemPackages = with pkgs; [ xdg-utils element-desktop iamb brave ];
  xdg.mime.defaultApplications = {
    "text/html" = "brave-browser.desktop";
    "x-scheme-handler/http" = "brave-browser.desktop";
    "x-scheme-handler/https" = "brave-browser.desktop";
    "x-scheme-handler/io.element.desktop" = "element-desktop.desktop";
  };
  qixPwReceiver.enable = lib.mkDefault true;
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
