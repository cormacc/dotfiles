# NVIDIA DGX Spark (GB10, aarch64-linux): a LAN inference host.
#
# Shares nixos-base.nix (user, locale, nix settings, GC, MooseFS, SSH) with
# the other hosts. The GPU, the NVIDIA kernel and driver, CUDA, Podman, fwupd
# and the DGX Dashboard come from the upstream hardware.dgx-spark module
# (github:graham33/nixos-dgx-spark). flake.nix evaluates this host with that
# flake's nixpkgs, not ours; see the comment on nixosConfigurations.spark.
{ inputs, lib, ... }:

{
  imports = [
    # The common desktop (sway, audio): the Spark is also a workstation.
    ../../nixos-desktop.nix
    ./vllm-qwen4-container.nix
  ];

  hardware.dgx-spark.enable = true;

  # The module sets nixpkgs.config.cudaSupport but does not apply upstream's
  # fixes overlay, which the graham33 cache is built with. Among other things
  # it caps the vLLM build's CUDA targets and parallel jobs, without which a
  # source build of vLLM runs for many hours or is OOM-killed on the Spark.
  nixpkgs.overlays = [ inputs.dgx-spark.overlays.fixes ];

  # graham33 Cachix (the NVIDIA kernel, driver and upstream packages, built
  # against the dgx-spark nixpkgs pin) and the Flox CUDA cache. These merge
  # into the substituters list from nixos-base.nix, not into
  # extra-substituters, because nixos-anywhere copies only
  # nix.settings.substituters and trusted-public-keys to the installer:
  # without them there, the install builds the kernel and driver from source.
  # The upstream module also adds Flox as an extra substituter.
  nix.settings = {
    substituters = [
      "https://graham33.cachix.org"
      "https://cache.flox.dev"
    ];
    trusted-public-keys = [
      "graham33.cachix.org-1:DqH72VpwSrACa3+L9eqh4bixjWx9IQUaxQtRh4gtkX8="
      "flox-cache-public-1:7F4OyH7ZCnFhcze3fJdfyXYLQw/aV7GEed86nQ7IsOs="
    ];
  };

  # The module enables Podman with dockerCompat and dockerSocket, which
  # nixpkgs asserts cannot coexist with Docker. nixos-base.nix sets Docker
  # with mkDefault, so a plain false wins.
  virtualisation.docker.enable = false;

  # Key-only SSH. Root takes the same keys so that strix can deploy with
  # `nixos-rebuild --target-host root@spark.internal` and set the cormacc
  # password after nixos-anywhere, which sets no passwords.
  services.openssh.settings = {
    PasswordAuthentication = false;
    KbdInteractiveAuthentication = false;
    PermitRootLogin = "prohibit-password";
  };
  users.users.cormacc.openssh.authorizedKeys.keyFiles = [ ./authorized_keys ];
  users.users.root.openssh.authorizedKeys.keyFiles = [ ./authorized_keys ];

  # herdr-core (Home Manager) runs as a user unit; linger keeps remote
  # herdr-app sessions alive after SSH logout, as on strix.
  users.users.cormacc.linger = true;

  # Noctalia stack under evaluation (design/log/2026-12-08-adopt-noctalia-shell.org).
  # Until rollout these settings stay here, so that the other desktop hosts
  # keep GDM; rollout moves them to nixos-desktop.nix and
  # nixos-workstation.nix.
  #
  # The Noctalia greeter on greetd, in place of GDM from nixos-desktop.nix.
  services.displayManager.gdm.enable = lib.mkForce false;
  # No greeter settings: the greeter takes its keyboard layouts and switch key
  # from /etc/X11/xorg.conf.d/00-keyboard.conf, which NixOS writes from
  # services.xserver.xkb, and any setting here makes NixOS overwrite the
  # greeter's state file, which holds the last session. systemd-localed reads
  # the same file, so niri (empty xkb block) gets the same layouts.
  services.displayManager.noctalia-greeter.enable = true;
  # Irish first, US second; both Shift keys together switch, as in the sway
  # and Hyprland configs (which also put US first on a Glove80; niri and the
  # greeter cannot set a layout per keyboard). Overrides the plain "ie" of
  # nixos-desktop.nix.
  services.xserver.xkb = {
    layout = lib.mkForce "ie,us";
    options = "grp:shifts_toggle";
  };
  # GDM unlocks the GNOME keyring at login; greetd needs this to do the same.
  security.pam.services.greetd.enableGnomeKeyring = true;

  # Hyprland (uwsm session) and niri sessions beside sway. The Home Manager
  # side (wayland/hypr, wayland/niri) and the Noctalia shell come from
  # homeConfigurations.spark.
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };
  programs.niri.enable = true;

  # GDM 51 needed a default session here (with none saved, it fell back to
  # its own gnome-greeter and the login failed). The Noctalia greeter keeps
  # the most recent session in its own state (greeter.toml); this setting
  # keeps sway, not the "niri" default of programs.niri, as the NixOS default.
  services.displayManager.defaultSession = "sway";

  # Fresh install from the dgx-spark nixpkgs pin. Do not change after install.
  system.stateVersion = "27.05";
}
