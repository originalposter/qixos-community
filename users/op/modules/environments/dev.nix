# Development nube. Needs `inputs.home-manager` and `inputs.nixvim` in specialArgs; set
# `qubesSplitSsh.vault` and `qixosBackup.repoNube`.
{ lib, ... }:
{
  imports = [
    ../profiles/dev-nube
    ../profiles/dev-lsp
    ../features/backup/client.nix
    ../profiles/basic-template
  ];
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
