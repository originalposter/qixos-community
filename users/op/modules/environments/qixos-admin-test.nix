# The management qube of the test suite: the admin's tools plus ssh over qrexec in both
# directions, so a dev nube can drive it and it can reach into the test nubes. Needs
# `inputs.qixCore` in specialArgs; set `qubesSshServer.authorizedKeys`.
#
# Not for a production admin. It runs an sshd, and qixos core puts the primary account in
# `wheel` with passwordless sudo, so a shell here is effectively root in a qube that holds
# admin API rights over every nube carrying its management tag.
#
# No split-ssh on purpose: a test admin should not depend on a vault outside its own
# management tag.
{ lib, pkgs, ... }:
{
  imports = [
    ../blueprints/qixos-admin.nix
    ../features/qubes-ssh-server.nix
    ../features/qubes-ssh-client.nix
    ../blueprints/basic-template
  ];
  environment.systemPackages = with pkgs; [ python3 ];
  qubesSshServer.enable = lib.mkDefault true;
  qubesSshClient.enable = lib.mkDefault true;
}
