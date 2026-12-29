# Shared list of nix substituters and trusted public keys.
#
# Single source of truth consumed by:
#   - flake.nix              (nixConfig.extra-substituters / extra-trusted-public-keys)
#   - nixos-base.nix         (nix.settings.substituters / trusted-public-keys)
#   - darwin-configuration.nix (nix.settings.substituters / trusted-public-keys)
#
# Host-specific caches (e.g. nix-amd-ai for strix) live in the host module
# and append via `extra-substituters` / `extra-trusted-public-keys` so they
# merge on top of this list rather than replacing it.
#
# In NixOS and nix-darwin, nix.settings.{substituters,trusted-public-keys}
# are list options: definitions from all modules merge, and the module adds
# cache.nixos.org. Only a raw nix.conf or the command line replaces the
# defaults with these names. Reserve the extra-* form for host-local
# additions.
#
# Flake nixConfig repeats only the common entries because it cannot select
# caches by platform. Linux system configurations also retain the Hyprland cache.
{ isLinux }:
{
  substituters = [
    "https://cache.nixos.org"
    "https://nix-community.cachix.org"
    "https://cache.numtide.com"
  ] ++ (if isLinux then [ "https://hyprland.cachix.org" ] else []);

  trustedPublicKeys = [
    "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
    "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
  ] ++ (if isLinux then [
    "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
  ] else []);
}
