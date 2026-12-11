# The management qube. Needs `inputs.qixCore` in specialArgs; set `qubesSplitSsh.vault`.
{ lib, ... }:
{
  imports = [
    ../blueprints/qixos-admin.nix
    ../features/qubes-split-ssh-client.nix
    ../blueprints/basic-template
  ];
  qubesSplitSsh.enable = lib.mkDefault true;
}
