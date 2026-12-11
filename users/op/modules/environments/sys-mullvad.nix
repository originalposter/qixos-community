# A netvm that routes through Mullvad. Its qube needs `providesNetwork = true` and a
# netvm of its own.
{ lib, ... }:
{
  imports = [ ../features/mullvad-netvm.nix ../profiles/basic-template ];
  services.mullvad-vpn.gui.enable = lib.mkDefault true;
}
