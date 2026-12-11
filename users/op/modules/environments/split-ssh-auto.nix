# An ssh key vault that signs without asking. Every key here signs for whoever dom0
# policy lets call qubes.SshAgent on this nube, so keep only keys meant for that here, and
# the policy to the nubes that need them.
{ lib, ... }:
{
  imports = [ ../features/qubes-split-ssh-server.nix ../blueprints/basic-template ];
  qubesSplitSshServer = {
    enable = lib.mkDefault true;
    keyDirs = lib.mkDefault [ ];
    autoKeyDirs = lib.mkDefault [ "/home/user/.ssh/keys" ];
  };
}
