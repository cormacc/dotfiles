# Common desktop for every host with a local seat, including the
# dual-purpose server/workstations (strix, spark): the Noctalia greeter, the
# sway, Hyprland (uwsm) and niri sessions, the Noctalia shell, kanshi and
# audio. Imported by nixos-workstation.nix (strix, xps15, t580) and by the
# spark host.
#
# NixOS installs the compositors, the shell and kanshi; the Home Manager
# modules under wayland/ hold only their user configuration. Each compositor
# config starts Noctalia and kanshi, so neither has a systemd user service
# (see wayland/sway/config/config).
{ pkgs, ... }:

{
  # Keyboard: Irish first, US second; both Shift keys together switch. NixOS
  # writes /etc/X11/xorg.conf.d/00-keyboard.conf from this, which the greeter
  # reads for its keymap and systemd-localed serves to niri (empty xkb block).
  # The sway and Hyprland configs also put US first on a Glove80; niri and the
  # greeter cannot set a layout per keyboard.
  services.xserver.xkb = {
    layout = "ie,us";
    variant = "";
    options = "grp:shifts_toggle";
  };

  hardware.graphics.enable = true;

  # Display manager: the Noctalia greeter on greetd.
  services.xserver.enable = true;
  services.displayManager.noctalia-greeter = {
    enable = true;
    # NixOS writes these to greeter.toml at each activation and boot. Since
    # noctalia-greeter 1.7 the last session is in sync.toml, so this loses no
    # state (upstream docs/user/configuration.md; the module description
    # predates it). The keymap comes from services.xserver.xkb, not from here.
    #
    # Show the greeter only on the centre desk monitor; the greeter turns the
    # other outputs off. Where it is not connected (undocked, strix, spark),
    # the greeter uses all outputs and keeps its lid handling. Not eDP-1: a
    # pinned output overrides the lid handling, so a closed lid would hold the
    # greeter (upstream docs/user/displays.md).
    settings.output.name = "LG Electronics LG HDR 4K 402NTEP5D292";
  };
  # programs.niri sets the default session to "niri" with mkDefault; keep
  # sway. The greeter itself starts the last session from its state file.
  services.displayManager.defaultSession = "sway";
  services.gnome.gnome-keyring.enable = true;
  # GDM unlocked the GNOME keyring at login; greetd needs this to do the same.
  security.pam.services.greetd.enableGnomeKeyring = true;

  # Bluetooth (headsets, input devices). The Noctalia shell controls
  # Bluetooth through BlueZ; the blueman system service stays until a seat
  # check shows that Noctalia's Bluetooth panel covers it.
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;

  # Audio
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    # 32-bit ALSA support is for i686 clients (Steam, Wine) on x86_64 hosts.
    alsa.support32Bit = pkgs.stdenv.hostPlatform.isx86_64;
    pulse.enable = true;
    # No jack.enable: it is deprecated because it sets a global
    # LD_LIBRARY_PATH. A JACK client links pipewire.jack itself (see
    # desktop/audio.nix) or runs under `pw-jack`.
  };

  # Required to install sway via home-manager
  # ... but we're installing via nixos
  #security.polkit.enable = true;

  # Sessions: sway, Hyprland (plain and uwsm) and niri.
  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
    extraOptions = [
      "--unsupported-gpu"
    ];
    extraSessionCommands = ''
    # SDL
    export SDL_VIDEODRIVER=wayland
    # QT (needs qt5.qtwayland in systemPackages):
    export QT_QPA_PLATFORM=wayland-egl
    export QT_WAYLAND_DISABLE_WINDOWDECORATION="1"
    # Fix for some Java AWT applications (e.g. Android Studio),
    # use this if they aren't displayed properly:
    export _JAVA_AWT_WM_NONREPARENTING=1
    '';
  };
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };
  programs.niri.enable = true;

  # Shell: bar, launcher, notifications, OSD, clipboard, lock screen,
  # wallpaper. No systemd.enable and no recommendedServices: spark needs
  # neither upower nor a power-profile daemon, so nixos-workstation.nix
  # enables those for the workstations.
  programs.noctalia.enable = true;

  environment.systemPackages = with pkgs; [
    # Output profiles (wayland/kanshi/config). Not services.kanshi: its user
    # service starts from graphical-session.target.
    kanshi
    # foot (the terminal in every compositor config) comes from Home Manager.
    ghostty
    qt5.qtwayland
  ];
}
