# Holds other nubes' restic repositories. See ../features/backup/repo.nix. Set `qubesSplitSsh.vault`.
#
# dom0 policy, in a file under /etc/qubes/policy.d/, for the nubes that back up:
#
#   qixos.ResticBackup * @tag:created-by-qixos-admin <this nube> allow
#
# The repositories go in ~/qixos-backup-repos here. To keep them on a server instead, set
# qixosBackupRepo.storage; see the module's header. Backups run unattended, so the ssh key
# that reaches a storage server belongs in a vault of its own whose keys sign without
# asking: name it in `qubesSplitSsh.extraVaults` and point
# `qixosBackupRepo.storage.sshAgent` at its socket, and ssh by hand here keeps asking the
# usual vault, `qubesSplitSsh.vault`. dom0 policy, so that only this nube can use it:
#
#   qubes.SshAgent * <this nube> <the unattended vault> allow
{ lib, ... }:
{
  imports = [ ../features/qubes-split-ssh-client.nix ../features/backup/repo.nix ../blueprints/basic-template ];
  qubesSplitSsh.enable = lib.mkDefault true;
  qixosBackupRepo.enable = lib.mkDefault true;
}
