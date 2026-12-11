# Discord clients. Needs `inputs.home-manager` in specialArgs.
{ lib, inputs, ... }:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ../blueprints/basic-template ];

  # These belong at the nixos level rather than inside home-manager, because
  # useGlobalPkgs below makes home-manager reuse the nixos `pkgs`.
  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [
    "discord-ptb-unwrapped"
    "discord-ptb"
  ];
  # Needed for vesktop to be compiled. The CVEs for this are not an issue in our case as far as I can tell.
  nixpkgs.config.permittedInsecurePackages = [ "pnpm-10.29.2" ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.user = { pkgs, ... }: {
      home.stateVersion = "24.05";
      home.packages = with pkgs; [
        discord-ptb
        webcord
      ];
      programs.vesktop = {
        enable = true;
        vencord.settings = {
          autoUpdate = true;
          autoUpdateNotification = true;
          notifyAboutUpdates = true;
          plugins = {
            ClearURLs.enabled = true;
            FixYoutubeEmbeds.enabled = true;
          };
        };
      };
    };
  };
}
