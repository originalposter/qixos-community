# The basic template with split-ssh. Set `qubesSplitSsh.vault`.
{ lib, ... }:
{
  imports = [ ../features/qubes-split-ssh-client.nix ../blueprints/basic-template ];
  qubesSplitSsh.enable = lib.mkDefault true;
}
