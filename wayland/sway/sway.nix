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
    # N.B. Install sway at OS level (NixOS: programs.sway). This module also
    # expects wayland.nix to be imported for common config, including the
    # Noctalia shell.

    # The config directory is edited in place, so link it out of the store.
    home.file."${config.xdg.configHome}/sway".source = config.lib.file.mkOutOfStoreSymlink "${sway-dotfiles-root}/config";

    # Generated beside the out-of-store config directory, and always present
    # (empty by default), because config/config includes it.
    xdg.configFile."sway-host/host.conf".text = config.dotfiles.sway.hostConfig;
  };
}
