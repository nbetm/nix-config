# Home-manager config shared across all hosts.
# Used purely as a symlink engine, with no programs.<tool>.enable.
{ pkgs, ... }:

{
  # This value determines the Home Manager release that your
  # configuration is compatible with. This helps avoid breakage
  # when a new Home Manager release introduces backwards
  # incompatible changes.
  #
  # You can update Home Manager without changing this value. See
  # the Home Manager release notes for a list of state version
  # changes in each release.
  home.stateVersion = "25.11";

  # Shell dotfiles
  home.file = {
    ".zshrc".source = ../../configs/shell/dot-zshrc;
    ".bashrc".source = ../../configs/shell/dot-bashrc;
    ".bash_profile".source = ../../configs/shell/dot-bash_profile;
    ".zshenv".source = ../../configs/shell/dot-zshenv;
    ".zprofile".source = ../../configs/shell/dot-zprofile;
    ".blerc".source = ../../configs/shell/dot-blerc;
    ".dir_colors".source = ../../configs/shell/dot-dir_colors;
    ".mdformat.toml".source = ../../configs/mdformat/dot-mdformat.toml;

    # Shell scripts and bins
    ".local/bin/seton".source = ../../configs/shell/dot-local/bin/seton;
    ".local/bin/ytdl".source = ../../configs/shell/dot-local/bin/ytdl;
    ".local/bin/aws-stage-creds".source = ../../configs/shell/dot-local/bin/aws-stage-creds;
    ".local/share/shell" = {
      source = ../../configs/shell/dot-local/share/shell;
      recursive = true;
    };

    # Sandbox
    ".local/bin/sb".source = ../../configs/sandbox/dot-local/bin/sb;
    ".ssh/config.d/sandbox".source = ../../configs/ssh/dot-ssh/config.d/sandbox;
    ".local/share/sandbox" = {
      source = ../../configs/sandbox/dot-local/share/sandbox;
      recursive = true;
    };

    # Tmux
    ".local/bin/sesh-picker".source = ../../configs/tmux/dot-local/bin/sesh-picker;
    ".local/bin/tmux-side-pane".source = ../../configs/tmux/dot-local/bin/tmux-side-pane;
    ".local/bin/tmux-float-session".source = ../../configs/tmux/dot-local/bin/tmux-float-session;
    ".local/bin/tmux-open-url".source = ../../configs/tmux/dot-local/bin/tmux-open-url;
    ".local/bin/tmux-session-cycle".source = ../../configs/tmux/dot-local/bin/tmux-session-cycle;

    # GH-Dash
    ".local/bin/ghd".source = ../../configs/gh-dash/dot-local/bin/ghd;

    # ZSH completions (manual, since nix packages do not provide them)
    ".zsh/completions" = {
      source = ../../configs/shell/dot-zsh/completions;
      recursive = true;
    };

    # Bash completions
    ".local/share/bash-completion/completions" = {
      source = ../../configs/shell/dot-local/share/bash-completion/completions;
      recursive = true;
    };

    # ZSH plugins
    ".zsh/plugins/zsh-autosuggestions".source = "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions";
    ".zsh/plugins/fast-syntax-highlighting".source =
      "${pkgs.zsh-fast-syntax-highlighting}/share/zsh/plugins/fast-syntax-highlighting";
  };

  # XDG config files
  xdg.configFile = {
    "sandbox" = {
      source = ../../configs/sandbox/dot-config/sandbox;
      recursive = true;
    };
    "bat" = {
      source = ../../configs/bat/dot-config/bat;
      recursive = true;
    };
    "btop" = {
      source = ../../configs/btop/dot-config/btop;
      recursive = true;
    };
    "delta" = {
      source = ../../configs/delta/dot-config/delta;
      recursive = true;
    };
    "direnv" = {
      source = ../../configs/direnv/dot-config/direnv;
      recursive = true;
    };
    "gh-dash" = {
      source = ../../configs/gh-dash/dot-config/gh-dash;
      recursive = true;
    };
    "git" = {
      source = ../../configs/git/dot-config/git;
      recursive = true;
    };
    "helix" = {
      source = ../../configs/helix/dot-config/helix;
      recursive = true;
    };
    "jj" = {
      source = ../../configs/jj/dot-config/jj;
      recursive = true;
    };
    "lazygit" = {
      source = ../../configs/lazygit/dot-config/lazygit;
      recursive = true;
    };
    "md2pdf.css".source = ../../configs/md2pdf/dot-config/md2pdf.css;
    "ncdu" = {
      source = ../../configs/ncdu/dot-config/ncdu;
      recursive = true;
    };
    "rex" = {
      source = ../../configs/rex/dot-config/rex;
      recursive = true;
    };
    "sesh" = {
      source = ../../configs/sesh/dot-config/sesh;
      recursive = true;
    };
    "starship.toml".source = ../../configs/starship/dot-config/starship.toml;
    "tmux" = {
      source = ../../configs/tmux/dot-config/tmux;
      recursive = true;
    };
    "tuicr" = {
      source = ../../configs/tuicr/dot-config/tuicr;
      recursive = true;
    };
    "tuicr/themes/nord-deep.tmTheme".source = ../../configs/bat/dot-config/bat/themes/nord-deep.tmTheme;
    "yamlfmt" = {
      source = ../../configs/yamlfmt/dot-config/yamlfmt;
      recursive = true;
    };
    "yazi" = {
      source = ../../configs/yazi/dot-config/yazi;
      recursive = true;
    };
    "yazi/flavors/tmtheme.xml".source = ../../configs/bat/dot-config/bat/themes/nord-deep.tmTheme;
  };
}
