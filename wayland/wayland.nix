{config, pkgs, ... }:

let
  wayland-dotfiles-root = "${config.home.homeDirectory}/dotfiles/wayland";
  commonSessionVariables = {
    #This should be set automatically by the terminal itself...
    #TERM = "xterm-ghostty";

    #Prevents java UIs showing up as a gray window on i3 and sway...
    _JAVA_AWT_WM_NONREPARENTING = 1;
    #Ensure sway-exec etc. can source executables installed by home-manager
    PATH = "${config.home.homeDirectory}/.nix-profile/bin:$PATH";
  };
in {
  #User environment
  home.sessionVariables = commonSessionVariables;
  #... and environment.d for gdm, kdm etc. that don't source user profile
  systemd.user.sessionVariables = commonSessionVariables;

  # N.B. Install the following packages at OS level
  # - sway, Hyprland, niri
  # - python3 (as nix-installed variant breaks some aur packages on Arch linux)

  # foot has a home-manager module, but its config file is linked with
  # mkOutOfStoreSymlink so that edits need no switch.
  home.packages = with pkgs; [
    # Generic desktop enablement...
    # .. N.B. these are likely installed automagically by NixOS
    xdg-desktop-portal-wlr
    xdg-desktop-portal-gtk
    adwaita-icon-theme
    font-awesome

    crosspipe # Patch bay for pipewire audio
    pavucontrol
    # Wayland...
    # ... notifications (Noctalia is the notification daemon)
    libnotify
    inotify-tools
    # ... clipboard
    # ... install this at system level...
    wl-clipboard # wl-copy and wl-paste for copy/paste from stdin / stdout
    wl-clipboard-x11
    # ... screen related etc.
    wluma
    brightnessctl
    kanshi # output profiles; each compositor config starts it
    # Disabling 4/11/2024 -- build error
    # wf-recorder
    # ... misc
    showmethekey # useful for identifying keycodes etc. for config
    foot #terminal
    jq # json parsing
    bc # gnu calculator -- used by wayland/sway/config/scale.sh

  ];

  home.pointerCursor = {
    enable = true;
    gtk.enable = true;
    x11.enable = true;
    package = pkgs.bibata-cursors;
    name = "Bibata-Modern-Ice";
    size = 16;
  };

  # Noctalia - shell (bar, launcher, notifications, OSD, clipboard, lock
  # screen, wallpaper, night light). Each compositor config starts it (see
  # wayland/sway/config/config for why there is no systemd user service).
  # Settings stay on Noctalia's defaults: programs.noctalia.settings is not
  # set, so the only settings source is the GUI state file below.
  programs.noctalia = {
    enable = true;
  };

  # The settings GUI writes overrides to this state file, and writes through a
  # symbolic link without replacing it, so GUI changes land in the repository.
  home.file."${config.xdg.stateHome}/noctalia/settings.toml".source = config.lib.file.mkOutOfStoreSymlink "${wayland-dotfiles-root}/noctalia/settings.toml";

  # kanshi - output profiles. Not services.kanshi: its user service starts
  # from graphical-session.target (see wayland/sway/config/config for why we
  # avoid that), so each compositor config starts kanshi instead.
  home.file."${config.xdg.configHome}/kanshi/config".source = config.lib.file.mkOutOfStoreSymlink "${wayland-dotfiles-root}/kanshi/config";

  # foot - terminal
  home.file."${config.xdg.configHome}/foot/foot.ini".source = config.lib.file.mkOutOfStoreSymlink "${wayland-dotfiles-root}/foot.ini";

  home.file."${config.xdg.configHome}/fontconfig/conf.d/51-monospace.conf".source = ./fontconfig.conf;

  # Terminfo not usually installed for kitty, which sets TERM=xterm-kitty
  home.shellAliases = {
    ssh = "TERM=linux ssh";
  };

}
