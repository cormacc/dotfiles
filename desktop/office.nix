{ config, lib, pkgs, ... }:

{
  home.packages = with pkgs; [
    simple-scan
    #graphics
    gimp3-with-plugins
    krita
  ]
  # cache.nixos.org has no aarch64-linux libreoffice for the pinned nixpkgs
  # (narinfo 404; x86_64-linux 200), so the spark host would compile it, and
  # a parallel compile there made the host unresponsive beside the vLLM server.
  ++ lib.optionals (!pkgs.stdenv.hostPlatform.isAarch64) [ libreoffice ]
  ++ [
    hyphen
    hunspell
    hunspellDicts.en_GB-ise
    hunspellDicts.en_US
  ];
}
