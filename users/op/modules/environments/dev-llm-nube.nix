# Development nube with the coding agents. Needs `inputs.home-manager`,
# `inputs.nixvim` and `inputs.claude-code-third-party` in specialArgs; set
# `qubesSplitSsh.vault` and `qixosBackup.repoNube`.
{ lib, ... }:
{
  imports = [
    ../blueprints/dev-nube
    ../blueprints/dev-lsp
    ../blueprints/llm-tools
    ../features/backup/client.nix
    ../blueprints/basic-template
  ];
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
