# Development nube. Needs `inputs.home-manager` and `inputs.nixvim` in specialArgs; set
# `qubesSplitSsh.vault` and `qixosBackup.repoNube`.
{ lib, ... }:
{
  imports = [
    ../blueprints/dev-nube
    ../blueprints/dev-lsp
    ../features/backup/client.nix
    ../blueprints/basic-template
  ];
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
