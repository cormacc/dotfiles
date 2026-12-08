{ config, pkgs, ... }:

{
  imports = [
    ./desktop/entertainment.nix
    ./desktop/audio.nix
  ];
}
