{ config, pkgs, ... }:

{
  imports = [
    ./home-core-linux.nix
    # Workstation
    ./wayland/wayland.nix
    ./wayland/sway/sway.nix
    ./wayland/hypr/hypr.nix
    ./wayland/niri/niri.nix
    ./editors/editors.nix
    ./desktop/web.nix
    ./dev/dev.nix
    ./dev/dev-linux.nix
    ./agents.nix
    ./desktop/spelling.nix
  ];
}
