{ config, pkgs, specialArgs, ... }:

let
  username = builtins.getEnv "USER";
  homedir = builtins.getEnv "HOME";
  # Standalone Home Manager only: Darwin applies Home Manager through
  # darwin-rebuild (the drs alias).
  flakePath = "${homedir}/dotfiles#${specialArgs.cfgName}";
in
{
  home.username = "${username}";
  home.homeDirectory = "${homedir}";

  imports = [
    ./home-core.nix
  ];

  home.packages = with pkgs; [
    inotify-info
  ];

  home.shellAliases = {
    hmb = "home-manager build --flake '${flakePath}' --impure";
    hms = "home-manager switch --flake '${flakePath}' --impure";
  };
}
