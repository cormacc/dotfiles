# Common desktop: the sway session and audio, for every host with a local
# seat, including the dual-purpose server/workstations (strix, spark). The
# Home Manager modules wayland/wayland.nix and wayland/sway/sway.nix configure
# the user half. Imported by nixos-workstation.nix (strix, xps15, t580) and by
# the spark host. Install sway, waybar and the terminals at the system level:
# the Home Manager config expects them there (see wayland/wayland.nix).
{ pkgs, ... }:

{
  # Keyboard
  services.xserver.xkb = {
    layout = "ie";
    variant = "";
  };

  hardware.graphics.enable = true;

  # Display manager etc.
  services.xserver.enable = true;
  services.displayManager.gdm.enable = true;
  services.gnome.gnome-keyring.enable = true;

  # Bluetooth (headsets, input devices). The Noctalia shell (wayland/wayland.nix)
  # controls Bluetooth through BlueZ; the blueman system service stays until
  # the Noctalia rollout removes the old stack.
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

  environment.systemPackages = with pkgs; [
    waybar
    # Install GPU accelerated terminals at os level
    kitty
    ghostty
    # ... kitty is the default terminal; foot is still installed via home-manager for the pi term extension
    qt5.qtwayland
  ];
}
