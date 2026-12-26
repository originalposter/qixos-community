{
  description = ''
    Realm config for the inline scenario: one AppVM whose configuration is written here,
    in a cluster configured inline, on the smoke suite's template.

    A cluster is configured inline or built from flakes, not both, so this cannot join
    smoke. It takes over smoke's template rather than cloning one, as broken-appvm does,
    and the next apply of smoke gives it back.
    '';

  inputs = {
  };

  outputs = { self, ... }:
  let
    adminName = "qixos-admin-test";
    # The key nubes/smoke authorizes, so the runner reaches this nube the same way.
    adminKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOeCCIMMNOjwlQFci5tqlTGJjZV3vnNeZIce2GoiGwkt qixos-admin-test";

    # This is written once and used both as the qube's name and inside its configuration.
    nubeName = "test-inline-nube";

    # These are the modules nubes/smoke gives its template. The shared template's system
    # then stays the same whichever of the two scenarios last switched it.
    smoke = i: [
      i.community.nixosModules.modules.features.qubes-ssh.server
      {
        qubesSshServer = {
          enable = true;
          authorizedKeys = [ adminKey ];
        };
      }
      i.community.nixosModules.modules.profiles.basic-template
      "${i.community}/tests/in-nube"
      { qixosTests.enable = true; }
    ];

    # The versions every nube here is built with, the admin included.
    pins = {
      # This is the nixpkgs that nubes/smoke's lock pins, so the shared template holds
      # one nixpkgs. Change it when that lock moves.
      nixpkgs = "https://releases.nixos.org/nixos/26.11/nixos-26.11.743.3fa8acbc070d/nixexprs.tar.zst";
      # QIXCORE=... ./to-test-admin points this at the core it ships.
      qixCore = { url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.3.0"; };
      community = { path = "../../.."; };
    };
  in {
    qixosConfigurations.inline = {
      # The test admin, which this scenario's apply switches. Keep these the modules of
      # nubes/standalones/qixos-admin-test, or the dev nube loses its ssh into the admin.
      admin = {
        properties.label = "black";
        inputs = pins;
        nube = i: {
          modules = [
            i.community.nixosModules.modules.environments.qixos-admin-test
            {
              qubesSshServer.authorizedKeys = [
                "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHrgdgAPOL58FlemsViJsw3DCphpQXWLuiNMasXECwPO claude@dev-nube"
              ];
              # admin-switches-itself writes a new value here before it switches, and
              # then reads it back from the running system.
              environment.etc."qixos-test/admin-marker".source = ./families/${adminName}/marker;
            }
          ];
          specialArgs.inputs = i;
        };
      };

      nubeClusters."test-smoke-template" = {
        inputs = pins // {
          # No nube uses this one. families/test-smoke-template.lock pins it to a commit
          # that does not exist, which only a template that starts from that lock keeps.
          fixture = { url = "git+https://github.com/nix-systems/default"; flake = false; };
        };

        template = {
          properties = {
            label = "red";
            memory = 4000;
            maxmem = 8000;
          };
          nube = i: { modules = smoke i; };
        };

        appVms.${nubeName} = {
          properties = {
            label = "red";
            netvm = "none";
            memory = 600;
          };
          nube = i: {
            modules = smoke i ++ [
              ({ lib, pkgs, ... }: {
                environment.etc."qixos-test/inline-config".text = nubeName;

                # The test is declared next to the file it checks for, because this module
                # is the inline configuration under test.
                qixosTests.tests.inline-config-reaches-the-nube = pkgs.writeShellApplication {
                  name = "inline-config-reaches-the-nube";
                  text = ''
                    grep -qx ${lib.escapeShellArg nubeName} /etc/qixos-test/inline-config
                    echo "this nube runs the configuration its realm config writes for it"
                  '';
                };
              })
            ];
          };
          deleteOnRemoval = true;
        };
      };
    };

    # The family above with a flake that names a directory in the template's /rw as one of
    # its inputs, and without the admin, so applying it does not switch the test admin.
    # Applied by `broken-appvm/inline-input-cannot-read-the-templates-private-volume`, and
    # by nothing else.
    qixosConfigurations.inlineWithTemplateReader =
      let
        base = self.qixosConfigurations.inline;
        family = base.nubeClusters."test-smoke-template";
      in
        builtins.removeAttrs base [ "admin" ] // {
          nubeClusters."test-smoke-template" = family // {
            inputs = family.inputs // { reader = { path = "../../nubes/template-reader"; }; };
          };
        };

    # The family above with an input from the smoke suite's config vault, on its live ref,
    # whose marker file test-inline-nube puts in /etc. The vault is one of the family's
    # AppVMs here, written inline, because applying a family without it would delete it.
    # Without the admin, so applying it does not switch the test admin. Applied by
    # `vault/vault-edit-reaches-the-nube`, which makes the repo the url names.
    qixosConfigurations.inlineWithVault =
      let
        base = self.qixosConfigurations.inline;
        family = base.nubeClusters."test-smoke-template";
        vault = "test-smoke-config-vault";
        nube = family.appVms.${nubeName};
      in
        builtins.removeAttrs base [ "admin" ] // {
          nubeClusters."test-smoke-template" = family // {
            # Without `fixture`: archiving stops at its pin, before `live`, and an AppVM's
            # build cannot fetch from a vault itself.
            inputs = builtins.removeAttrs family.inputs [ "fixture" ] // {
              live = { url = "git+ssh://${vault}.qube/switch-fixture?ref=refs/qixos/live"; flake = false; };
            };
            appVms = {
              ${nubeName} = nube // {
                nube = i: nube.nube i // {
                  modules = (nube.nube i).modules ++ [
                    { environment.etc."qixos-test/vault-marker".source = "${i.live}/marker"; }
                    # A git fetch from nix-daemon through the template's updates proxy. The
                    # marker in its name is new each run, so neither the template's store nor
                    # the binary cache has it.
                    ({ pkgs, lib, ... }: {
                      environment.etc."qixos-test/git-fetch".source = pkgs.fetchgit {
                        name = "git-fetch-${lib.removeSuffix "\n" (builtins.readFile "${i.live}/marker")}";
                        url = "https://github.com/octocat/Hello-World";
                        rev = "7fd1a60b01f91b314f59955a4e4d4e80d8edf11d";
                        hash = "sha256-gdkPz7VJ8ZOwJ5oetnuXBXPkkHlOsU7w0PghYjWgpAo=";
                      };
                    })
                  ];
                };
              };
              # As smoke has it, which builds it from nubes/smoke instead.
              ${vault} = {
                properties = {
                  label = "red";
                  netvm = "none";
                  memory = 400;
                };
                nube = i: { modules = smoke i ++ [ i.community.nixosModules.modules.features.config-vault ]; };
                deleteOnRemoval = true;
              };
            };
          };
        };
  };
}
