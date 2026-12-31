{ config, pkgs, ... }:

{
  # Heavyweight or rarely used applications, for the primary workstation only.
  # `desktop/llm-desktop.nix` needs the codex-desktop Home Manager module,
  # which `homeConfigurations.full` in flake.nix adds.
  imports = [
    ./desktop/llm-desktop.nix
    ./desktop/office.nix
    ./dev/zeal.nix
    ./editors/spacemacs/spacemacs.nix
    ./nmd/maestral.nix
  ];
}
