# A template for trying things out: boot messages on the console, no plymouth.
{ pkgs, ... }:
{
  imports = [ ../profiles/basic-template ];
  environment.systemPackages = with pkgs; [ alacritty ];
  boot.plymouth.enable = false;
  boot.kernelParams = [
    "console=tty0"
    "console=hvc0"
    "systemd.log_level=info"
    "systemd.show_status=true"
  ];
}
