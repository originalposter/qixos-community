# A Forgejo to review changes on, with the dev environment around it. Needs
# `inputs.home-manager` and `inputs.nixvim` in specialArgs; set `qubesSplitSsh.vault` and
# `qixosBackup.repoNube`.
#
# Each qube reaching this Forgejo needs a dom0 policy line, in a file under
# /etc/qubes/policy.d/, one per client qube:
#
#   qubes.ConnectTCP +3000 <client nube> <this nube> allow
#
# Pasting a credential in from the password vault needs a dom0 qixos.PasswordPaste line
# naming this qube, as for the browser.
{ lib, ... }:
{
  imports = [
    ../features/forgejo.nix
    ../blueprints/dev-nube
    ../blueprints/dev-lsp
    ../features/qubes-ssh-client.nix
    ../features/qix-pw/receiver.nix
    ../features/backup/client.nix
    ../blueprints/basic-template
  ];
  # git ignores a bare repo it only found by searching, so one committed inside a
  # checkout cannot run commands from its config.
  programs.git = {
    enable = true;
    config.safe.bareRepository = lib.mkDefault "explicit";
  };
  # Pushes to the config vault over ssh with a split-ssh key, hence the agent.
  qubesSshClient = { enable = lib.mkDefault true; useAgent = lib.mkDefault true; };
  qixPwReceiver.enable = lib.mkDefault true;
  qixosBackup = { enable = lib.mkDefault true; automatic = lib.mkDefault true; };
}
