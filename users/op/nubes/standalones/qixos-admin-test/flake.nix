{
  description = ''
    QixOS management qube for the test suite.

    The production admin plus ssh access over qrexec, so a dev nube can drive it.
    Its configuration is modules/environments/qixos-admin-test.nix.

    Do not point a production admin's QIXOS_ADMIN_FLAKE at this config. It runs an
    sshd, and qixos core puts the primary account in `wheel` with passwordless sudo,
    so a shell here is effectively root in this qube - which holds admin API rights
    over every nube carrying its management tag.

    Installs as a second admin by running install.sh with QIXOS_ADMIN_NAME and
    QIXOS_ADMIN_FLAKE pointed here; it gets its own base template and management tag,
    sharing nothing with the production admin.
    '';

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";

    opQixCommunity = {
      url = "path:../../../";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    qixCore = {
      url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.3.0";
    };
  };

  outputs = { self, nixpkgs, qixCore, opQixCommunity, ... }:
  {
    qixosStandaloneConfigurations.default = qixCore.lib.mkNubeStandalone { inherit nixpkgs; } {
      modules = [
        opQixCommunity.nixosModules.modules.environments.qixos-admin-test
        {
          qubesSshServer.authorizedKeys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHrgdgAPOL58FlemsViJsw3DCphpQXWLuiNMasXECwPO claude@dev-nube"
          ];
        }
      ];
      specialArgs.inputs = { inherit qixCore; };
    };

    nixosConfigurations.default = self.qixosStandaloneConfigurations.default.nixosConfigurations.default;
  };
}
