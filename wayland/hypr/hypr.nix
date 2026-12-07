{config, pkgs, ... }:

let
  hypr-dotfiles-root = "${config.home.homeDirectory}/dotfiles/wayland/hypr";
in {

  # N.B. Install the following packages at OS level
  # - hyprland (NixOS: programs.hyprland, with withUWSM = true)
  # - hyprlock (NixOS: programs.hyprlock)
  # - waybar (as nix-installed variant has privilege issues with hyprland IPC)
  # This module also expects wayland.nix to be imported for common config

  home.packages = with pkgs; [
    grimblast    # screenshots (scripts/screenshot.sh)
    hyprshutdown # graceful exit outside a uwsm session (modes.lua)
  ];

  # Hyprland reads ~/.config/hypr/hyprland.lua; the Lua modules beside it are
  # edited in place, so link the directory out of the store.
  home.file."${config.xdg.configHome}/hypr".source = config.lib.file.mkOutOfStoreSymlink "${hypr-dotfiles-root}/config";

  # uwsm sources this file for every uwsm-managed session. Hyprland upstream
  # asks for session environment variables here, not in hyprland.lua.
  # See https://wiki.hypr.land/useful-utilities/uwsm/
  xdg.configFile."uwsm/env".source = "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh";
}
