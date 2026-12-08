{ config, pkgs, ... }:

{
  imports = [
    ./nmd/nmd.nix
    ./desktop/llm-desktop.nix
  ];
}
