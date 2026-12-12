# Development nube with the coding agents. Needs `inputs.home-manager`,
# `inputs.nixvim` and `inputs.claude-code-third-party` in specialArgs; set
# `qubesSplitSsh.vault` and `qixosBackup.repoNube`.
{ lib, ... }:
{
  imports = [
    ../profiles/dev-nube
    ../profiles/dev-lsp
    ../profiles/llm-tools
    ../features/backup/client.nix
    ../profiles/basic-template
  ];
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
