{config, ... }:

let
  hypr-dotfiles-root = "${config.home.homeDirectory}/dotfiles/wayland/hypr";
in {

  # N.B. Install Hyprland at OS level (NixOS: programs.hyprland, with
  # withUWSM = true). This module also expects wayland.nix to be imported for
  # common config, including the Noctalia shell.

  # Hyprland reads ~/.config/hypr/hyprland.lua, which is edited in place, so
  # link the directory out of the store.
  home.file."${config.xdg.configHome}/hypr".source = config.lib.file.mkOutOfStoreSymlink "${hypr-dotfiles-root}/config";

  # uwsm sources this file for every uwsm-managed session. Hyprland upstream
  # asks for session environment variables here, not in hyprland.lua.
  # See https://wiki.hypr.land/useful-utilities/uwsm/
  xdg.configFile."uwsm/env".source = "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh";
}
