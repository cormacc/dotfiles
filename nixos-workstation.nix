# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ config, pkgs, specialArgs, ... }:

let
  # FIXME: curl 8.23.0 rejects the resume flag that the fetchurl builder
  # always adds when the request also sends POST data, which segger-jlink
  # needs to accept the licence (https://github.com/NixOS/nixpkgs/issues/580434).
  # Fetch without resume. Name and hash match fetchurl, so the store path is
  # unchanged. Remove when the issue is fixed.
  seggerJlinkNoResume = final: prev: {
    segger-jlink = prev.segger-jlink.override {
      fetchurl = { url, hash, curlOpts ? "" }:
        prev.stdenvNoCC.mkDerivation {
          name = baseNameOf url;
          nativeBuildInputs = [ prev.curl ];
          SSL_CERT_FILE = "${prev.cacert}/etc/ssl/certs/ca-bundle.crt";
          impureEnvVars = prev.lib.fetchers.proxyImpureEnvVars;
          outputHashMode = "flat";
          outputHash = hash;
          buildCommand = ''
            curl --fail --location --retry 3 ${curlOpts} \
              --output "$out" ${prev.lib.escapeShellArg url}
          '';
        };
    };
  };
in
{
  imports = [
    ./nixos-base.nix
    ./nixos-desktop.nix
  ];

  # flake.nix applies linuxOverlays only to the Home Manager pkgs set; NixOS
  # builds its own pkgs, so the overlays it needs must be listed here.
  # microchip provides mplab-x-unwrapped for services.udev.packages below.
  # seggerJlinkNoResume replaces segger-jlink's source fetcher (see above).
  nixpkgs.overlays = [
    specialArgs.inputs.microchip.overlays.default
    seggerJlinkNoResume
  ];

  # Use latest kernel for workstations
  boot.kernelPackages = pkgs.linuxPackages_latest;

  #This is to allow maestral (dropbox sync client) to work with the nasty Neuromod dropbox mess
  boot.kernel.sysctl."fs.inotify.max_user_watches" = 1048576;

  services.printing.enable = true;

  # Laptop bits
  services.thermald.enable = true;
  # Battery and power-profile widgets of the Noctalia shell. Not in
  # nixos-desktop.nix: on spark neither does anything (no battery, and no
  # power-profiles-daemon driver for its CPU). tlp conflicts with
  # power-profiles-daemon.
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  # OpenGL: hardware.graphics.enable is in nixos-desktop.nix.
  # ... on 24.05
  # hardware.opengl = {
  #   enable = true;
  #   # driSupport = true;
  #   # driSupport32Bit = true;
  # };

  # The display manager, the sessions, the shell and audio are in
  # nixos-desktop.nix.

  # Desktop environments
  # services.desktopManager.gnome.enable = true;

  # Compatibility shim for dynamic binaries....
  # See https://github.com/mic92/envfs
  # services.envfs.enable = true;

  # Dev tools...
  services.udev.packages = [
    pkgs.nrf-udev
    pkgs.openocd
    pkgs.segger-jlink
    # MPLAB-X is installed per project via a devshell, but udev rules must be
    # installed on the host for hardware tools (PICkit, ICD etc.).
    pkgs.mplab-x-unwrapped
    # The XC compilers' licence manager (xclm) opens every USB device to look for a
    # dongle and logs "Access denied" for each one that it cannot open. Give the
    # seat user access to all USB devices. The rule must sort before
    # 73-seat-late.rules, which applies the uaccess tag, so extraRules
    # (99-local.rules) is too late.
    (pkgs.writeTextDir "lib/udev/rules.d/71-usb-uaccess.rules" ''
      SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", TAG+="uaccess"
    '')
  ];

  # segger-jlink (needed for its udev rules above) is unfree and pulls in the
  # insecure segger-jlink-qt4. allowUnfree is set in nixos-base.nix; the
  # remaining overrides live only here, on the NixOS system nixpkgs config
  # (the Home Manager pkgs set in flake.nix does not use segger-jlink).
  # Match on pname, not name-version: permittedInsecurePackages needs the exact
  # version and broke on each nixpkgs bump (810 -> 952 -> 970).
  nixpkgs.config.allowInsecurePredicate =
    pkg: pkgs.lib.getName pkg == "segger-jlink-qt4";
  nixpkgs.config.segger-jlink.acceptLicense = true;


  # List packages installed in system profile. To search, run:
  # $ nix search wget
  # `--alternate-editor=` (empty value) makes emacsclient start `emacs --daemon`
  # on demand instead of failing with "can't find socket"; there is no
  # services.emacs unit. Written as the long `=` form so consumers that split
  # $EDITOR on whitespace without shell quoting still pass an empty value.
  environment.variables.EDITOR = pkgs.lib.mkForce "emacsclient --alternate-editor= -nw";
  # No "-n": git resolves GIT_EDITOR -> core.editor -> VISUAL -> EDITOR, so
  # VISUAL (not EDITOR) is what `git commit` actually runs on this host, and
  # -n (--no-wait) would make emacsclient return before the commit buffer is
  # edited, aborting with an empty message. See design/log/2026-09-03-bootstrap-standalone-emacs-config.org.
  environment.variables.VISUAL = "emacsclient --alternate-editor= -c";

  environment.systemPackages = with pkgs; [
    # Install system python at OS level...
    # ... this keeps home-manager config compatible with Arch linux package management
    python3
    pipenv
    # Temporary workaround for https://github.com/NixOS/nixpkgs/issues/544083 - July 2026
    (poetry.overridePythonAttrs (old: {
      doCheck = false;
    }))
    # poetry
    # Virtual machines etc.
    qemu SDL2

    # segger-jlink
    openocd
  ];
}
