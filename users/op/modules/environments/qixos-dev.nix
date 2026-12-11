# The nube QixOS is developed in: dev-llm-nube plus ssh to the test admin, a forwarded
# port to the review forge and split-gpg. Needs `inputs.home-manager`, `inputs.nixvim` and
# `inputs.claude-code-third-party` in specialArgs. Set `qubesSplitSsh.vault`,
# `qixosBackup.repoNube`, `qubes.gpgSplitClient.vaultName` and the forwards in
# `qubesTcpForward`.
{ lib, ... }:
{
  imports = [
    ../blueprints/dev-nube
    ../blueprints/dev-lsp
    ../blueprints/llm-tools
    ../qubes-ssh-client.nix
    ../qubes-tcp-forward.nix
    ../evq/packages/qubes-gpg-split/client
    ../backup/client.nix
    ../blueprints/basic-template
  ];
  qubesSshClient.enable = lib.mkDefault true;
  qubes.gpgSplitClient.enable = lib.mkDefault true;
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
