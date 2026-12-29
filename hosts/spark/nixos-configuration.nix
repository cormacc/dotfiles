# NVIDIA DGX Spark (GB10, aarch64-linux): a LAN inference host.
#
# Shares nixos-base.nix (user, locale, nix settings, GC, MooseFS, SSH) with
# the other hosts. The GPU, the NVIDIA kernel and driver, CUDA, Podman, fwupd
# and the DGX Dashboard come from the upstream hardware.dgx-spark module
# (github:graham33/nixos-dgx-spark); services.qwen4, services.flashnext and
# services.lemonade come from the spark-recipes input. flake.nix evaluates this host with that
# flake's nixpkgs, not ours; see the comment on nixosConfigurations.spark.
{ inputs, lib, pkgs, ... }:

{
  imports = [
    # The common desktop (greeter, sessions, Noctalia, audio): the Spark is
    # also a workstation.
    ../../nixos-desktop.nix
    # Qwen4, Qwen3.8-Flash-Next and DeepSeek V4.1 Flash, one at a time on
    # port 8000, and the spark-model switcher.
    ./models.nix
  ];

  hardware.dgx-spark.enable = true;

  # The module sets nixpkgs.config.cudaSupport but does not apply upstream's
  # fixes overlay, which the graham33 cache is built with. Among other things
  # it caps the vLLM build's CUDA targets and parallel jobs, without which a
  # source build of vLLM runs for many hours or is OOM-killed on the Spark.
  nixpkgs.overlays = [
    inputs.dgx-spark.overlays.fixes
    # sway 1.12 builds with -Werror and fails on the dgx-spark pin (d67c86a):
    # libinput 1.32 adds LIBINPUT_CONFIG_SCROLL_CIRCULAR, which its switch
    # does not handle. nixpkgs 634ef3af2 adds sway's fix; this applies the
    # same patch until the pin has it, and skips it once the package does.
    (final: prev: {
      # The attribute name must not depend on old.patches, which reads
      # finalAttrs: only the value is conditional.
      sway-unwrapped = prev.sway-unwrapped.overrideAttrs (old:
        let
          name = "handle-libinput-config-scroll-circular.patch";
          patches = old.patches or [ ];
        in {
          patches = patches ++ prev.lib.optional (!prev.lib.any (p: (p.name or "") == name) patches)
            (prev.fetchpatch2 {
              inherit name;
              url = "https://github.com/swaywm/sway/commit/1652c54b73f67df17b7b4ab0b0f7048204aa8104.patch?full_index=1";
              hash = "sha256-BZGG0e9vTwCNe1j5J0QUA7wKfqxSEz3w5OH8PgvIL+k=";
            });
        });
    })
  ];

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

  # spark-ds41f (DeepSeek V4.1 Flash) drives a rootful Docker daemon through
  # `docker`, locally, over non-interactive SSH and from transient units. The
  # podman group may use the rootful socket; homeConfigurations.spark's
  # containers.conf puts cormacc's podman CLI in remote mode against it.
  users.users.cormacc.extraGroups = [ "podman" ];
  # spark-ds41f starts its memory guard with `sudo systemd-run`. A transient
  # unit inherits only the manager's environment, whose PATH lacks bash and
  # docker. NixOS units set their own PATH, so this reaches no managed unit.
  systemd.settings.Manager.DefaultEnvironment = "PATH=/run/wrappers/bin:/run/current-system/sw/bin";
  # spark-ds41f's memory guard and compaction run `sudo -n`. The podman group
  # is already root-equivalent, so a sudo password adds little here.
  security.sudo.wheelNeedsPassword = false;
  # disko's 2 GiB swap partition leaves the 4 KiB kernel little room to page
  # out idle host processes while a large model holds most of the memory.
  swapDevices = [ { device = "/var/lib/swapfile"; size = 16 * 1024; } ];
  # spark-ds41f's doctor and launch preflight run python3 on the node over SSH.
  environment.systemPackages = [ pkgs.python3 ];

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

  # Lemonade (lemond) on the CUDA llama.cpp engine, with the same LAN-facing
  # settings as strix (hosts/strix/nixos-configuration.nix), so that clients
  # can use either host. Off: services.qwen4 serves Qwen4 faster and holds
  # 73-81 GB of the unified memory, so both cannot keep Qwen4 loaded.
  services.lemonade = {
    enable = false;
    host = "0.0.0.0";
    port = 13305;
    openFirewall = true;
    allowedOrigins = map (h: "http://${h}:13305") [
      "spark"
      "spark.internal"
      "spark.local"
    ];
    # lemond's HTTP timeout to its backends (upstream default 600 s). 3600 s
    # matches strix and lets a long generation finish.
    settings.global_timeout = 3600;
    # lemond's ctx_size auto-tune (-1) falls back to 4096 here, probably
    # because nvidia-smi reports the GB10's unified memory as [N/A]. 65536 was
    # measured to load Qwen4-35B-A3B.
    settings.ctx_size = 65536;
    # Qwen4's native window (context_length 1048576 in the GGUF), which is
    # also what auto-tune picks on strix. Measured on the Spark: the load at
    # this size uses about 70 GB of the 121 GB.
    recipeOptions."builtin.Qwen4-35B-A3B-GGUF".ctx_size = 1048576;
  };

  # aarch64-linux remote builder for the hosts that import
  # nixos-spark-builder.nix. nix-ssh gets only the Nix daemon (ForceCommand),
  # not a shell; it must be trusted so that the Spark accepts unsigned
  # derivations and inputs from the client daemons.
  nix.sshServe = {
    enable = true;
    write = true;
    trusted = true;
    protocol = "ssh-ng";
    keys = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile ./nix-builder-keys));
  };

  # Every build on the Spark, remote or local, runs in the nix-daemon cgroup.
  # An uncapped aarch64 source build beside the resident model has hung the
  # Spark (design/log/2026-12-06-install-nixos-on-the-dgx-spark.org,
  # Gotchas), so cap the cgroup below the memory that Qwen4 leaves free.
  # No MemoryHigh: it throttled an over-limit build until it stalled instead
  # of failing (design/log/2026-12-11-spark-remote-builder.org). At MemoryMax
  # the kernel reclaims page cache first, then kills the build.
  # OOMPolicy=continue keeps the daemon running when the kernel kills a build.
  systemd.services.nix-daemon.serviceConfig = {
    MemoryMax = "24G";
    OOMPolicy = "continue";
  };

  # Fresh install from the dgx-spark nixpkgs pin. Do not change after install.
  system.stateVersion = "27.05";
}
