{ config, pkgs, ... }:

{
  # Dropbox alternative
  home.packages = with pkgs; [
    maestral
    maestral-gui
  ];
}
