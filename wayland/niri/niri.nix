{config, ... }:

{
  # N.B. Install niri at OS level (NixOS: programs.niri). This module also
  # expects wayland.nix to be imported for common config, including the
  # Noctalia shell.

  # config.kdl is edited in place, so link it out of the store.
  xdg.configFile."niri/config.kdl".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/wayland/niri/config.kdl";
}
