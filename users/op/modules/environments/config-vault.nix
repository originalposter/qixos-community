# Serves git repositories of configuration to other nubes. See ../blueprints/config-vault.
# Set `qubesSplitSsh.vault` and `qixosBackup.repoNube`.
#
# dom0 policy, in a file under /etc/qubes/policy.d/. The realm reads, with the repository
# as the argument, and the pusher is named. See ../features/qubes-git-client.nix.
#
#   qixos.ReadConfigVault  +qixos-community @tag:created-by-qixos-admin <this nube> allow
#   qixos.WriteConfigVault +qixos-community <the pushing nube>          <this nube> ask
#
# The repos are created by hand, once, and this serves what is there:
#
#   git init ~/config-vault/qixos-community
{ lib, ... }:
{
  imports = [
    ../blueprints/config-vault
    ../features/qubes-split-ssh-client.nix
    ../features/backup/client.nix
    ../blueprints/basic-template
  ];
  qubesSplitSsh.enable = lib.mkDefault true;
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
