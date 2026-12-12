# A nube for trying things out. Needs `inputs.home-manager` in specialArgs; set
# `qubesSplitSsh.vault`.
{ lib, pkgs, inputs, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    ../features/qubes-split-ssh/client.nix
    ../profiles/basic-template
  ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.user = { pkgs, ... }: {
      home.stateVersion = "24.05";
      home.packages = with pkgs; [ brave ];
      programs.firefox.enable = true;
    };
  };

  qubesSplitSsh.enable = lib.mkDefault true;
  environment.systemPackages = with pkgs; [ signal-desktop ];

  systemd.user.services.qixos-user-test = {
    description = "qixos user systemd test marker";
    wantedBy = [ "default.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = pkgs.writeShellScript "qixos-user-test" ''
        echo "started at $(date)" > /tmp/qixos-user-test.marker
      '';
    };
  };
}
