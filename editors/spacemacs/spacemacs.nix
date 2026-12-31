{ config, pkgs, inputs, ... }:

let
  # Spacemacs alone is held at Emacs 30.2 via the rev-pinned `nixpkgs-spacemacs`
  # flake input -- 31.1 breaks it, and nixpkgs no longer carries an `emacs30-*`
  # attribute. PATH `emacs` and every other config track the main nixpkgs.
  pkgsSpacemacs = import inputs.nixpkgs-spacemacs {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };

  # Pinned 30.2 Emacs used only by the `spacemacs` alias below. Not on PATH.
  spacemacsEmacs = (pkgsSpacemacs.emacsPackagesFor pkgsSpacemacs.emacs).emacsWithPackages
    (epkgs: [ epkgs.vterm ]);

  #Use xdg-config layout for spacemacs
  sessionVariables = {
    SPACEMACSDIR = "${config.xdg.configHome}/spacemacs";
    # Its org and plantuml layers read the jar; the primary config runs the
    # `plantuml` command instead.
    PLANTUML_JAR = "${pkgs.plantuml}/lib/plantuml.jar";
  };
in {
  #User environment
  home.sessionVariables = sessionVariables;
  #... and environment.d for gdm, kdm etc. that don't source user profile
  systemd.user.sessionVariables = sessionVariables;

  # Launched via the `spacemacs` alias on the pinned 30.2 build; deliberately not
  # at ~/.config/emacs, which holds the default literate config (emacs.nix).
  home.file."${config.xdg.configHome}/emacs-spacemacs" = {
    recursive = true;
    source = builtins.fetchGit {
      url = "https://github.com/syl20bnr/spacemacs";
      ref = "develop";
    };
  };
  # Editable in place, so an edit needs no Home Manager switch.
  home.file."${config.xdg.configHome}/spacemacs".source = config.lib.file.mkOutOfStoreSymlink
    "${config.home.homeDirectory}/dotfiles/editors/spacemacs";

  home.shellAliases.spacemacs = "${spacemacsEmacs}/bin/emacs --init-dir ${config.xdg.configHome}/emacs-spacemacs";
}
