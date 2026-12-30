{ config, lib, pkgs, ... }:

let
  # Live-editable link into this directory of the dotfiles checkout.
  emacsDotfile = path: config.lib.file.mkOutOfStoreSymlink
    "${config.home.homeDirectory}/dotfiles/editors/emacs/${path}";

  # nixpkgs sets PUPPETEER_EXECUTABLE_PATH only where its chromium builds, which excludes
  # Darwin, so mmdc there cannot start a browser. Point it at the google-chrome cask from
  # darwin-configuration.nix; --set-default keeps a caller's own value.
  mermaidCli =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.symlinkJoin {
        name = "mermaid-cli-${pkgs.mermaid-cli.version}";
        paths = [ pkgs.mermaid-cli ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/mmdc --set-default PUPPETEER_EXECUTABLE_PATH \
            "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
        '';
      }
    else pkgs.mermaid-cli;

  commonSessionVariables = {
    #emacs/org need to find plantuml jar rather than binary
    PLANTUML_JAR = "${pkgs.plantuml}/lib/plantuml.jar";
  };
in {
  #User environment
  home.sessionVariables = commonSessionVariables;
  #... and environment.d for gdm, kdm etc. that don't source user profile
  systemd.user.sessionVariables = lib.mkIf pkgs.stdenv.hostPlatform.isLinux commonSessionVariables;

  programs.pandoc.enable = true;
  programs.texlive.enable = true;

  #N.B. See dev.nix for font installation...
  home.packages = with pkgs; [
    (aspellWithDicts (dicts: with dicts; [en ga]))
    ripgrep
    libvterm-neovim
    # org export
    zip #for ODT export
    # Other...
    libtool
    cmake
    gnumake
    gcc
    # dirvish file previews (`fd' comes from programs.fd in shell/shell.nix,
    # 7z from p7zip). Each missing program makes dirvish warn on first use.
    vips # vipsthumbnail -- images
    ffmpegthumbnailer # video thumbnails
    mediainfo # audio/video metadata
    poppler-utils # pdftoppm -- pdf
    imagemagick # magick -- fonts
    # charts
    plantuml
    # plantuml-c4
    # jdk21
    graphviz
    mermaidCli
    # Layer dependencies.
    # TODO: install these in project flakes instead maybe?
    #       ... though the layers are enabled in global config ...
    # ... bash
    bash-language-server
    # ... c/c++
    # FIXME: Causing an installation error as of 26/08/2025
    # cmake-language-server
    clang-tools
    # ... python
    pyright
    black
    # ... clojure
    # Installed via clojure.nix
    # clj-kondo
    # joker
    # clojure-lsp
    # ...
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    # GNOME desktop settings are not used by native macOS Emacs.
    gsettings-desktop-schemas
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
    # Dired's GNU long options need GNU ls. Emacs selects `gls' by itself, and
    # the prefixed build does not shadow the BSD tools in the shell.
    coreutils-prefixed
  ];

  home.file.".local/bin/md2org".source=./bin/md2org;
  home.file.".local/bin/org2md".source=./bin/org2md;

  # Emacs and dependencies
  programs.emacs = {
    enable = true;
    # Linux: the pure GTK build is a native Wayland client. The default X11
    # build runs under XWayland, which Hyprland draws at scale 1 and stretches
    # to the output's fractional scale, so text is blurred. Darwin keeps the
    # default (native macOS) build.
    package = lib.mkIf pkgs.stdenv.hostPlatform.isLinux pkgs.emacs-pgtk;
    extraPackages = (epkgs: [ epkgs.vterm ]);
  };

  # Minimal literate config -- the *default* configuration, so bare `emacs`
  # (and `emacsclient --alternate-editor=`) picks it up through the normal XDG
  # startup search, with no alias and no --init-dir.
  #
  # Same out-of-store pattern as Corgi: the three sources are editable in place
  # and the containing directory stays writable, so elpaca clones, the tangled
  # config.el, and eln caches live in ~/.config/emacs, not in the repo.
  xdg.configFile."emacs/early-init.el".source = emacsDotfile "minimal/early-init.el";
  xdg.configFile."emacs/init.el".source = emacsDotfile "minimal/init.el";
  xdg.configFile."emacs/config.org".source = emacsDotfile "minimal/config.org";


  # Alternate distributions (Spacemacs is in spacemacs.nix)

  # ... Corgi emacs... a clojure-focused minimal config with spacemacs-like keybindings
  # See https://github.com/corgi-emacs/corgi

  # Keep the config files editable in place, but leave the containing directory
  # writable so Emacs runtime state does not end up in the dotfiles repository.
  xdg.configFile."emacs-corgi/bootstrap.el".source = emacsDotfile "corgi/bootstrap.el";
  xdg.configFile."emacs-corgi/early-init.el".source = emacsDotfile "corgi/early-init.el";
  xdg.configFile."emacs-corgi/init.el".source = emacsDotfile "corgi/init.el";
  xdg.configFile."emacs-corgi/user-keys.el".source = emacsDotfile "corgi/user-keys.el";
  xdg.configFile."emacs-corgi/user-signals.el".source = emacsDotfile "corgi/user-signals.el";


  # Bare `emacs` loads the default / literate config
  home.shellAliases = {
    cemacs = "emacs --init-dir ~/.config/emacs-corgi";
  };
}
