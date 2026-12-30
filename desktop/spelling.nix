{ config, pkgs, ... }:

{
  # Separate from office.nix: applications outside the office suite also find
  # these dictionaries through the user profile.
  home.packages = with pkgs; [
    hyphen
    hunspell
    hunspellDicts.en_GB-ise
    hunspellDicts.en_US
  ];
}
