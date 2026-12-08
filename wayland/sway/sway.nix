{config, lib, pkgs, ... }:

let
  sway-dotfiles-root = "${config.home.homeDirectory}/dotfiles/wayland/sway";
  # $term_float opens a small floating window; each terminal names the
  # app_id and the size in characters with different flags.
  terminals = {
    ghostty = ''
      set $term ghostty
      set $term_cwd $term
      set $term_float $term --class floating_shell -o initial_window_width=82c -o initial_window_height=25c
    '';
    foot = ''
      set $term foot
      set $term_cwd $term
      set $term_float $term --app-id floating_shell --window-size-chars 82x25
    '';
  };
in {
  options.dotfiles.sway.terminal = lib.mkOption {
    type = lib.types.enum (builtins.attrNames terminals);
    default = "ghostty";
    description = ''
      Terminal that the sway bindings and waybar actions open ($term,
      $term_cwd, $term_float). The spark host uses foot, because Ghostty's
      OpenGL renderer draws garbled output with the NVIDIA GB10 driver.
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

    # Generated beside the out-of-store config directory, which is shared by
    # every host; config/config includes it after definitions.conf.
    xdg.configFile."sway-host/terminal.conf".text = terminals.${config.dotfiles.sway.terminal};
  };
}
