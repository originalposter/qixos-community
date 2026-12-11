# A netvm that routes through Mullvad. Its qube needs `providesNetwork = true` and a
# netvm of its own.
{ lib, ... }:
{
  imports = [ ../blueprints/mullvad-netvm.nix ../blueprints/basic-template ];
  services.mullvad-vpn.gui.enable = lib.mkDefault true;
}
