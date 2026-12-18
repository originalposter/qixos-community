# The gui agent's keymap script runs in the X session, as the unit systemd's xdg
# autostart generator makes from qubes-keymap.desktop. This checks that it runs, not
# which layout X has: with dom0 on a plain `us` the Xorg default would pass for it.
{ config, lib, pkgs, ... }:
{
  config = lib.mkIf config.services.qubes.gui.enable {
    qixosTests.tests.keyboard-layout-follows-dom0 = pkgs.writeShellApplication {
      name = "keyboard-layout-follows-dom0";
      runtimeInputs = [ config.systemd.package pkgs.coreutils ];
      text = ''
        export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
        unit='app-qubes\x2dkeymap@autostart.service'

        # A nube answers ssh before its X session is up. Wait on the unit, not the
        # autostart target, which can be reached a moment before the unit starts.
        deadline=$((SECONDS + 60))
        until systemctl --user is-active --quiet "$unit"; do
          if [ "$SECONDS" -ge "$deadline" ]; then
            if systemctl --user is-active --quiet xdg-desktop-autostart.target; then
              echo "the X session started, but $unit is not running after 60s:" >&2
              systemctl --user status --no-pager "$unit" >&2 || true
            else
              echo "no X session on this nube after 60s" >&2
            fi
            exit 1
          fi
          sleep 1
        done

        echo "$unit is running"
      '';
    };
  };
}
