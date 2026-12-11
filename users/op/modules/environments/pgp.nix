# The split-gpg backend: it holds the private keys and serves crypto over qrexec. Its
# qube must have no netvm. The matching client module belongs in the qubes that consume
# it. Set `qixosBackup.repoNube`.
{ lib, pkgs, ... }:
{
  imports = [
    ../features/evq/packages/qubes-gpg-split/server
    ../features/backup/client.nix
    ../blueprints/basic-template
  ];
  qubes.gpgSplitServer.enable = lib.mkDefault true;
  qubes.gpgSplitServer.pinentry = lib.mkDefault pkgs.pinentry-gnome3;
  # gnupg is for managing the keyring by hand in this qube. The
  # split-gpg services do not use it -- they carry their own.
  environment.systemPackages = with pkgs; [ gnupg sequoia-sq ];
  qixosBackup.enable = lib.mkDefault true;
}
