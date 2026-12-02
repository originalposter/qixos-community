{ pkgs, nixvim, ... }:
{
  imports = [ nixvim.homeModules.nixvim ];
  programs.nixvim = import ./nixvim.nix { inherit pkgs; } // {
    enable = true;
    nixpkgs.pkgs = pkgs;
  };

  home.stateVersion = "24.05";
  home.packages = with pkgs; [
    xclip
    nerd-fonts.jetbrains-mono
    vim
    ruff
    uv
  ];
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    # Required for my dotfiles to properly load development stuff for nvim
    PROFILE_TYPE = "dev-qube";
  };

  # Programs
  programs.git = {
    enable = true;
    settings = {
      user.name = "op";
      user.email = "op@qixos.org";
      init.defaultBranch = "master";
      pull.rebase = true;
      alias = {
        gr = "log --oneline --graph --decorate";
        gra = "log --oneline --graph --decorate --all";
        grs = "log --graph --pretty=format:'%Cred%h%Creset - %Cblue%G?%Creset %s %C(yellow)%d %C(bold blue)<%an>'";
        s = "status";
        merge-feature = "!f() { git merge --no-ff -m \"Merge feature '$1'\" \"$1\"; }; f";
      };
    };
  };

  programs.tmux = {
    enable = true;
    keyMode = "vi";
    shortcut = "b";
    terminal = "tmux-256color";
    escapeTime = 0;
  };

  #programs.neovim = {
  #  enable = true;
  #  defaultEditor = true;
  #};
  # Symlink neovim conf to dotfiles
  #xdg.configFile."nvim".source = "${dotfiles}/.config/nvim";

  #programs.alacritty = {
  #  enable = true;
  #  settings.shell.program = "${pkgs.zsh}/bin/zsh";
  #};

  programs.bash.enable = true;
  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = false;
    initContent = ''
      ns() {
        local pkgs=(''${@/#/nixpkgs#})
        nix shell "''${pkgs[@]}"
      }
    '';
    shellAliases = {
      here = "alacritty </dev/null &>/dev/null & disown";
    };
  };

  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      git_branch.symbol = " ";
      directory.truncation_length = 3;
      # Styles follow the cursor colour in the basic template's alacritty config.
      directory.style = "bold #e5c07b";
      git_branch.style = "#458588";
      git_status.style = "#d5c4a1";
      cmd_duration.style = "#d5c4a1";
      character = {
        success_symbol = "[❯](bold #e5c07b)";
        error_symbol = "[❯](bold #fb4934)";
      };
    };
  };
  
  programs.fzf = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;
    enableFishIntegration = true;
    tmux.enableShellIntegration = true;
  };

  programs.fish = {
    enable = true;
    functions = {
      ns.body = ''
        set pkgs (string replace -r '^' 'nixpkgs#' -- $argv)
        nix shell $pkgs
      '';
    };
  };
}
