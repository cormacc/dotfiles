{config, lib, pkgs, ... }:

let
  sway-dotfiles-root = "${config.home.homeDirectory}/dotfiles/wayland/sway";
in {
  options.dotfiles.sway.hostConfig = lib.mkOption {
    type = lib.types.lines;
    default = "";
    example = "output HDMI-A-1 scale 1.5";
    description = ''
      Sway configuration lines for this host only. The config directory is
      shared by every host, so host-specific settings such as an output scale
      go here instead.
    '';
  };

  config = {
    # N.B. Install the following packages at OS level
    # - sway
    # - waybar (as nix-installed variant has privilege issues with hyprland)
    # This module also expects wayland.nix to be imported for common config

    # The following packages have home-manager modules, but convenient to
    # install directly and link their config files using mkOutOfStoreSymlink
    # - waybar
    # - foot
    home.packages = with pkgs; [
      # ... screenshots
      sway-contrib.grimshot
      # Install this at system level -- PAM issues authenticating otherwise
      # swaylock
    ];

    # programs.swayr = {
    #   enable=true;
    #   systemd.enable = true;
    # };

    home.file."${config.xdg.configHome}/sway".source = config.lib.file.mkOutOfStoreSymlink "${sway-dotfiles-root}/config";

    # Generated beside the out-of-store config directory, and always present
    # (empty by default), because config/config includes it.
    xdg.configFile."sway-host/host.conf".text = config.dotfiles.sway.hostConfig;
  };
}
