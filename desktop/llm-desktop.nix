{ config, lib, pkgs, ... }:

{
  home.packages = with pkgs; [
    claude-desktop
  ];

  programs.codexDesktopLinux = {
    enable = true;
    #linuxFeatures = [ "" ];
  };
}
