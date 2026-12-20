{
  description = ''
    Realm config for the smoke scenario: one template, one AppVM, owned by the test
    admin. Applying this twice with no change between is the suite's first test.
    '';

  inputs = {
  };

  outputs = { self, ... }:
  let
    # Every qube the suite creates starts with `test-`, whatever the scenario, so a
    # name alone says whether a qube is disposable. The scenario name follows, so
    # teardown can identify its own work by prefix rather than by remembering what
    # it made.
    prefix = "test-smoke-";
    adminName = "qixos-admin-test";

    # `smoke` with some of its AppVMs dropped. Derived rather than restated so the
    # deletion fixtures cannot drift from the config the rest of the suite applies.
    withoutAppVms = names:
      let
        base = self.qixosConfigurations.smoke;
        clusterName = "${prefix}template";
        cluster = base.nubeClusters.${clusterName};
      in
        base // {
          nubeClusters = base.nubeClusters // {
            ${clusterName} = cluster // {
              appVms = builtins.removeAttrs cluster.appVms names;
            };
          };
        };
  in {
    qixosConfigurations.smoke = {
      # A standalone nube, kept between runs like the template below: no deleteOnRemoval,
      # so other scenarios' applies leave it and its own store keeps its closure, and only
      # what changed is rebuilt. It boots its own configuration rather than switching to
      # one, so it is what shows the AppVM switch unit on a qube with nothing to switch to.
      standaloneNubes."${prefix}standalone" = {
        properties = {
          label = "red";
          # A standalone's build fetches through its own netvm, not the updates proxy.
          netvm = "sys-net";
          # Enough to evaluate its own configuration, which a template does for an AppVM.
          memory = 1500;
        };
        localFlake = {
          path = "./users/op/tests/nubes/smoke";
          output = "qixosTemplateConfigurations.smoke";
        };
      };

      nubeClusters."${prefix}template" = {
        template = {
          properties = {
            label = "red";

            # Enough to evaluate every configuration in the cluster at once. An AppVM
            # takes its own memory from its template unless it sets one, so each below
            # says what it needs rather than inheriting this.
            memory = 4000;
            maxmem = 8000;
          };
          localFlake = {
            # Relative, so it resolves against the git root of this repo and that
            # whole root is what gets shipped to the nube.
            path = "./users/op/tests/nubes/smoke";
            output = "qixosTemplateConfigurations.smoke";
          };

          # No deleteOnRemoval, unlike the AppVM below. Teardown would otherwise
          # discard the template and every run would pay for a fresh clone and a
          # full nixos-rebuild. Isolation survives the compromise because the AppVM
          # is still destroyed and recreated, and its root volume is a fresh
          # copy-on-write snapshot of the template each time. What is given up is
          # isolation of the template's own state between runs: a test that writes
          # to the template can poison later runs.
        };

        appVms."${prefix}nube" = {
          # Every value here differs from the qubes default on purpose. One that matches
          # proves nothing: apply would set nothing and the check would still pass.
          properties = {
            label = "red";
            netvm = "sys-net";
            memory = 1337;
            maxmem = 7331;
            vcpus = 3;
            autostart = true;
            includeInBackups = false;
            qrexecTimeout = 123;
            shutdownTimeout = 91;
            templateForDispvms = true;
            defaultDispvm = "${prefix}dvm";
          };

          # Above the 2 GiB qubes gives a new AppVM's private volume, so applying this
          # to a nube that was just created has to grow it. A value at or below the
          # default would leave the volume check asserting a floor that was already met
          # before qixos-rebuild touched anything.
          #
          # No root size. An AppVM's root is a snapshot of its template's and qubes will
          # not resize it, which the unit tests cover; a template that exists to be
          # resized is the place to check the other half.
          volumes.private = "3 GiB";

          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.smoke";
          };
          deleteOnRemoval = true;
        };

        # Something for `${prefix}nube` to name as its defaultDispvm. Nothing runs here:
        # it exists to be referenced, which is also what exercises the validation that a
        # defaultDispvm target really does carry templateForDispvms.
        appVms."${prefix}dvm" = {
          properties = {
            label = "red";
            netvm = "none";
            templateForDispvms = true;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.smoke";
          };
          deleteOnRemoval = true;
        };

        # Split password entry's destination half. Its tests need a running X session,
        # so unlike the nube above this one has to be started, not merely created.
        appVms."${prefix}password" = {
          properties = {
            label = "red";
            netvm = "none";
            memory = 400;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.password";
          };
          deleteOnRemoval = true;
        };

        # The split-gpg backend. Its tests call it from inside itself, so no client qube
        # and no dom0 `qubes.Gpg` policy are needed to run them.
        #
        # netvm = "none" because that is what the module asks of a qube holding keys and
        # cannot enforce itself. Nothing here depends on it, which is the point: a
        # backend that quietly gained a netvm should look wrong in this file.
        appVms."${prefix}gpg" = {
          properties = {
            label = "red";
            netvm = "none";
            memory = 400;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.gpg";
          };
          deleteOnRemoval = true;
        };

        # A qube of its own, since its admin test pushes to it and reboots it.
        appVms."${prefix}config-vault" = {
          properties = {
            label = "red";
            netvm = "none";
            memory = 400;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.configVault";
          };
          deleteOnRemoval = true;
        };

        # Backups, with this nube as its own repo nube. Its tests wipe and restore
        # /rw/qixos/backup. No netvm: the module is meant for nubes that have none.
        appVms."${prefix}backup" = {
          properties = {
            label = "red";
            netvm = "none";
            memory = 600;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.backup";
          };
          deleteOnRemoval = true;
        };

        # A pair for the ssh host key checks, which need two AppVMs of one cluster to
        # compare with each other and with their template. Two rather than reusing the
        # nubes above: the memory check destroys `${prefix}nube` when it finishes and
        # the password nube is rebooted by its own tests, so borrowing either would
        # make the order of CHECKS in `run` load bearing.
        #
        # No netvm. Nothing here reaches the network, and a host key test that could
        # would be a worse test.
        appVms."${prefix}ssh-a" = {
          properties = {
            label = "red";
            netvm = "none";
            memory = 400;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.sshIdentity";
          };
          deleteOnRemoval = true;
        };

        appVms."${prefix}ssh-b" = {
          properties = {
            label = "red";
            netvm = "none";
            memory = 400;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.sshIdentity";
          };
          deleteOnRemoval = true;
        };

        # A nube serving as another qube's netvm, and the qube it serves. providesNetwork
        # is the whole of what makes it one: its inner config is the plain smoke nube's,
        # since qixos core turns the netvm side on from what dom0 says the qube is.
        #
        # A pair of their own rather than borrowing `${prefix}nube`. The deletion fixtures
        # drop that one, and a downstream still naming it would block the drop.
        #
        # Named so the downstream sorts first: the suite halts its qubes in name order,
        # and qubes will not halt a netvm that a running qube still uses.
        appVms."${prefix}netvm" = {
          properties = {
            label = "red";
            netvm = "sys-net";
            providesNetwork = true;
            memory = 400;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.smoke";
          };
          deleteOnRemoval = true;
        };

        appVms."${prefix}downstream" = {
          properties = {
            label = "red";
            netvm = "${prefix}netvm";
            memory = 400;
          };
          localFlake = {
            path = "./users/op/tests/nubes/smoke";
            output = "qixosAppConfigurations.smoke";
          };
          deleteOnRemoval = true;
        };
      };
    };

    # Both of the below are applied by `deletion/dispvm-template-deletion-is-ordered`,
    # and by nothing else.
    #
    # Drops the dispvm template together with the nube naming it. Qubes accepts that
    # only in one order, so this is what the ordering has to get right. Both carry
    # deleteOnRemoval, which is what makes qixos-rebuild remove them at all.
    qixosConfigurations.smokeWithoutDispvmPair =
      withoutAppVms [ "${prefix}dvm" "${prefix}nube" ];

    # Drops only the dispvm template, leaving `${prefix}nube` naming a qube this config
    # no longer declares. No ordering resolves that, so apply has to refuse before
    # deleting anything.
    qixosConfigurations.smokeWithoutDvm =
      withoutAppVms [ "${prefix}dvm" ];

    # `${prefix}gpg` moved to a family of its own, applied by the same test before the two
    # above. Both of those declare neither, so they move it back and delete
    # `${prefix}spare`, which qubes accepts only once nothing uses it as a template. Its
    # template is a copy of the one above with deleteOnRemoval, and never switched.
    qixosConfigurations.smokeWithSpareFamily =
      let
        withoutGpg = withoutAppVms [ "${prefix}gpg" ];
        cluster = self.qixosConfigurations.smoke.nubeClusters."${prefix}template";
      in
        withoutGpg // {
          nubeClusters = withoutGpg.nubeClusters // {
            "${prefix}spare" = cluster // {
              template = cluster.template // { deleteOnRemoval = true; };
              appVms."${prefix}gpg" = cluster.appVms."${prefix}gpg";
            };
          };
        };

    # `smoke` plus one AppVM that cannot be built. Applied by
    # `broken-appvm/one-broken-appvm-leaves-its-siblings-built`, and by nothing else. The
    # next apply of `smoke` evicts it again.
    qixosConfigurations.smokeWithBrokenAppVm =
      let
        base = self.qixosConfigurations.smoke;
        clusterName = "${prefix}template";
        cluster = base.nubeClusters.${clusterName};
      in
        base // {
          nubeClusters = base.nubeClusters // {
            ${clusterName} = cluster // {
              appVms = cluster.appVms // {
                "${prefix}broken" = {
                  properties = {
                    label = "red";
                    netvm = "none";
                  };
                  localFlake = {
                    path = "./users/op/tests/nubes/smoke";
                    output = "qixosAppConfigurations.broken";
                  };
                  deleteOnRemoval = true;
                };
              };
            };
          };
        };

    # The smoke template with one AppVM, whose own flake names a directory in the
    # template's /rw as an input. Applied by
    # `broken-appvm/appvm-flake-cannot-read-the-templates-private-volume`, and by nothing
    # else. No other AppVM, so the apply locks only the one under test, and the next
    # apply of `smoke` brings the rest back.
    qixosConfigurations.smokeWithTemplateReader =
      let
        base = self.qixosConfigurations.smoke;
        clusterName = "${prefix}template";
      in
        base // {
          nubeClusters = base.nubeClusters // {
            ${clusterName} = base.nubeClusters.${clusterName} // {
              appVms."${prefix}reader" = {
                properties = {
                  label = "red";
                  netvm = "none";
                };
                localFlake = {
                  path = "./users/op/tests/nubes/template-reader";
                  output = "qixosAppConfigurations.reader";
                };
                deleteOnRemoval = true;
              };
            };
          };
        };

    # Never applied. `smoke/vault-relocks-live-flakes` runs `qixos-rebuild relock`
    # on it, and the url names the fixture repo that test makes in the vault.
    qixosConfigurations.relock = {
      standaloneNubes."${prefix}relock" = {
        properties.label = "red";
        remoteFlake = {
          url = "git+ssh://${prefix}config-vault.qube/relock-fixture?ref=refs/qixos/live&dir=live";
          output = "unused";
        };
      };
    };
  };
}
