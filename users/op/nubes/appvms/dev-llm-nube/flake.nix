{
  description = ''
    development nube with LLM tooling - the dev-nube environment plus the coding
    agents
    '';

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    claude-code-third-party = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    opQixCommunity = {
      url = "path:../../../";
    };

    qixCore = {
      url = "git+https://github.com/originalposter/qixos?ref=refs/tags/v0.2.0";
    };

  };

  outputs = { self, home-manager, nixvim, claude-code-third-party, opQixCommunity, qixCore, ... }:
  {
    qixosAppConfigurations.default = qixCore.lib.mkNubeApp {
      modules = [
        opQixCommunity.nixosModules.modules.environments.dev-llm-nube
        {
          qubesSplitSsh.vault = "split-ssh-nube";
          qixosBackup.repoNube = "backup-repo-nube";
        }
      ];
      specialArgs.inputs = { inherit home-manager nixvim claude-code-third-party; };
    };
  };
}
