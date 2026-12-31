{
  description = "NixOS / nix-darwin configuration";
  # See here for a well commented nixos + home-manager modular config: # https://github.com/TLATER/dotfiles

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # Emacs 30.2 pinned to nixpkgs @ 2026-08-25, scoped to Spacemacs only.
    # Spacemacs is incompatible with Emacs 31.1; every other config (and PATH
    # `emacs`) tracks the main nixpkgs input. A rev-pinned URL is immutable, so
    # `nix flake update` cannot move it -- bump deliberately if Spacemacs is
    # ever ported. Consumed only by editors/spacemacs/spacemacs.nix.
    nixpkgs-spacemacs.url = "github:nixos/nixpkgs/ac6b2166e7a9375683b8e98f860f273222337b16";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Keep Darwin on its own input so it can be pinned independently when an
    # upstream macOS regression requires it.
    nixpkgs-darwin.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager-darwin = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    # Optional: Declarative tap management
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };

    microchip = {
      url = "github:cormacc/nix-microchip";
      # url = "/home/cormacc/dev/nix-microchip";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # IMPORTANT: do NOT add `inputs.nixpkgs.follows` for inputs with cachix caches
    # Doing so bypasses the cache, triggering full source rebuilds.

    nur.url  = "github:nix-community/NUR";
    nix-amd-ai.url = "github:noamsto/nix-amd-ai";
    codex-desktop.url = "github:ilysenko/codex-desktop-linux";
    # DGX Spark (GB10, aarch64-linux) hardware module: NVIDIA kernel and
    # driver, CUDA config, Podman, DGX Dashboard, vLLM module. No follows: the
    # spark host is evaluated with this input's own nixpkgs, which the
    # graham33 Cachix is built against; see nixosConfigurations.spark.
    dgx-spark.url = "github:graham33/nixos-dgx-spark";
    # The spark model servers (services.qwen4, services.flashnext,
    # services.lemonade). It follows
    # dgx-spark so that its package outputs and checks use the host's nixpkgs
    # pin.
    spark-recipes = {
      url = "github:cormacc/nixos-spark-recipes";
      inputs.dgx-spark.follows = "dgx-spark";
    };

    # Upstream pi flake. No binary cache: the overlay builds from source with
    # `final.callPackage`, so following our nixpkgs costs nothing.
    # Track `stable`, not `main`: upstream CI fast-forwards `stable` to a
    # release only after the Nix build of that release succeeds, and nixpkgs'
    # pi-coding-agent can lag behind upstream releases.
    pi = {
      url = "github:earendil-works/pi/stable";
      inputs.nixpkgs.follows = "nixpkgs";
      # Only used for upstream's own packages.x86_64-darwin output.
      inputs.nixpkgs-darwin-x64.follows = "nixpkgs-darwin";
    };

    claude-desktop = {
      # url = "github:aaddrick/claude-desktop-debian";
      url = "github:tomsch/claude-desktop-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-babashka.url = "github:cormacc/nix-babashka";
    # Upstream Herdr release builds: nixpkgs' herdr-desktop and herdr-core lag
    # upstream. Its overlay ignores this nixpkgs; follows only trims the lock.
    nix-herdr-app = {
      url = "github:cormacc/nix-herdr-app";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # NOTE: nixConfig must be a literal attrset of literals — nix parses it
  # before evaluating the flake, so it cannot reference `let`-bound
  # imports. Keep only platform-neutral caches here; Linux-only caches live
  # in system modules. Keep common entries in sync with lib/nix-caches.nix,
  # the source of truth for running-system settings in nixos-base.nix and
  # darwin-configuration.nix.
  nixConfig = {
    # NOTE: trusted-users here only applies when the flake is evaluated by an
    # already-trusted user. For a fresh NixOS install, also set trusted-users
    # in your NixOS module (e.g. nix.settings.trusted-users in nixos-base.nix).
    trusted-users = ["root" "@wheel" "cormacc"];
    extra-substituters = [
      "https://cache.nixos.org"
      "https://nix-community.cachix.org"
      #Not sure whether this last one is in use...
      "https://cache.numtide.com"
    ];
    extra-trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  outputs = { self, nixpkgs, nixpkgs-darwin, home-manager, home-manager-darwin, nix-darwin, nix-homebrew, homebrew-core, homebrew-cask, microchip, claude-desktop, codex-desktop, rust-overlay, nur, pi, nix-amd-ai, nix-babashka, nix-herdr-app, ... } @inputs:
    let
      system = "x86_64-linux";
      linuxOverlays = [
        claude-desktop.overlays.default
        microchip.overlays.default
        nur.overlays.default
        pi.overlays.default
        rust-overlay.overlays.default
        nix-babashka.overlays.default
        nix-herdr-app.overlays.default
        # Local packages: pkgs/<name>/default.nix -> pkgs.<name>
        (import ./pkgs/overlay.nix)
      ];
      darwinOverlays = [
        pi.overlays.default
        nix-babashka.overlays.default
        nix-herdr-app.overlays.default
      ];
      # pkgs = nixpkgs.legacyPackages.${system};
      # One overlaid package set per Linux system: x86_64 for the workstation
      # profiles, aarch64 for the DGX Spark's Home Manager profile.
      mkLinuxPkgs = sys: import nixpkgs {
        system = sys;
        config = {
          allowUnfree = true;
        };
        overlays = linuxOverlays;
      };
      pkgs = mkLinuxPkgs system;
    in {
      # Local packages (pkgs/<name>/default.nix) exposed as flake outputs so
      # they can be built directly, e.g. `nix build .#<name> --impure`. This is
      # the exact same attrset the overlay injects into the Linux Home Manager
      # `pkgs` set above (callPackage-wired against the fully-overlaid pkgs), so there
      # is no duplication and new pkgs/<name>/ dirs appear automatically.
      packages.${system} = (import ./pkgs/overlay.nix) pkgs pkgs;

      # Shared with the homelab flake (cormacc/homelab), which owns the
      # infrastructure hosts. `base` reads specialArgs.hostName.
      nixosModules = {
        base = ./nixos-base.nix;
        boot-default = ./nixos-boot-default.nix;
      };

      nixosConfigurations = {
        # Standalone home-manager pattern (os config separate from user env)
        # is the canonical approach -- os-level tweaking should happen less
        # often than local environment changes.
        xps15 = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs;
            hostName = "xps15";
          };
          modules = [
            # envfs.nixosModules.envfs
            ./nixos-nvidia.nix
            ./hosts/xps15/hardware-configuration.nix
            ./hosts/xps15/nixos-configuration.nix
            ./nixos-workstation.nix
            ./nixos-gaming.nix
          ];
        };
        # Framework Desktop / AMD Ryzen AI Max+ 395 (Strix Halo) — local LLM
        # server. Mirrors xps15's standalone-Home-Manager split: NixOS is
        # built as `.#strix`, Home Manager remains `.#default`. NVIDIA is
        # dropped (iGPU + NPU only). `inputs.nix-amd-ai.nixosModules.default`
        # supplies `hardware.amd-npu` (XRT/XDNA/Lemonade/ROCm/Vulkan).
        strix = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs;
            hostName = "strix";
          };
          modules = [
            inputs.nix-amd-ai.nixosModules.default
            ./hosts/strix/hardware-configuration.nix
            ./hosts/strix/nixos-configuration.nix
            ./nixos-boot-default.nix
            ./nixos-workstation.nix
            ./nixos-gaming.nix
            ./nixos-spark-builder.nix
          ];
        };
        # NVIDIA DGX Spark (GB10, aarch64-linux) -- LAN inference host,
        # installed with nixos-anywhere from the disko layout.
        #
        # Evaluated with dgx-spark's nixpkgs, not ours: a NixOS module takes
        # its packages from the importing system's package set, the upstream
        # module and its fixes overlay (vLLM, CUDA, the NVIDIA kernel) are
        # built and cached against that pin, and branch spark (83b1f54) found
        # aarch64 vLLM broken under cudaSupport in our pin. Do not inject our package set with
        # nixpkgs.pkgs: it discards the module's nixpkgs.config (cudaSupport)
        # and overlays. disko also comes from dgx-spark's inputs, which pin it
        # to the same nixpkgs.
        spark = inputs.dgx-spark.inputs.nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs;
            hostName = "spark";
          };
          modules = [
            inputs.dgx-spark.inputs.disko.nixosModules.disko
            inputs.dgx-spark.nixosModules.dgx-spark
            inputs.spark-recipes.nixosModules.default
            ./hosts/spark/disk-config.nix
            ./hosts/spark/hardware-configuration.nix
            ./hosts/spark/nixos-configuration.nix
            ./nixos-base.nix
            ./nixos-boot-default.nix
          ];
        };
        t580 = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs;
            hostName = "t580";
          };
          modules = [
            # If re-enabling nvidia on t580, import ./nixos-nvidia.nix and
            # set `dotfiles.nvidia.legacy = true;` -- it has a pre-Turing
            # Quadro.
            ./hosts/t580/hardware-configuration.nix
            ./nixos-boot-default.nix
            ./nixos-workstation.nix
            ./nixos-gaming.nix
          ];
        };
      };

      # Agent skills + pi extensions (incl. the `agent-org-memory` pi
      # package) live in the github:cormacc/dotagents repo, registered
      # here as a git submodule under `agents/` and wired by agents.nix.

      homeConfigurations = {
        default = home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            ./home.nix
            ./home-work.nix
          ];
          extraSpecialArgs = {
            cfgName = "default";
            inherit inputs system;
          };
        };
        # Primary development workstation (xps15): `default` plus the
        # heavyweight and rarely used applications.
        full = home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            ./home.nix
            ./home-work.nix
            ./home-full.nix
            codex-desktop.homeManagerModules.default
          ];
          extraSpecialArgs = {
            cfgName = "full";
            inherit inputs system;
          };
        };
        minimal = home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            ./home-core-linux.nix
          ];
          extraSpecialArgs = {
            cfgName = "minimal";
            inherit inputs system; };
        };
        # DGX Spark: the workstation profile without the work layer, on our
        # nixpkgs for aarch64-linux (the dgx-spark pin is for the NixOS host
        # only). `cfgName` must match the attribute: the `hms` alias builds
        # `~/dotfiles#<cfgName>`.
        spark = home-manager.lib.homeManagerConfiguration {
          pkgs = mkLinuxPkgs "aarch64-linux";
          modules = [
            ./home.nix
            { dotfiles.sway.hostConfig = "output HDMI-A-1 scale 1.5"; }
            {
              # The rootful daemon serves the model containers, which
              # spark-ds41f drives as cormacc from shells and transient units
              # alike; an environment variable would miss the units.
              xdg.configFile."containers/containers.conf".text = ''
                [engine]
                remote = true
                active_service = "rootful"

                [engine.service_destinations.rootful]
                uri = "unix:///run/podman/podman.sock"
              '';
            }
          ];
          extraSpecialArgs = {
            cfgName = "spark";
            inherit inputs;
            system = "aarch64-linux";
          };
        };
      };

      # Build darwin config using:
      # $ darwin-rebuild switch --flake '/Users/cormacc/dotfiles#Cormacs-MacBook-Air' --impure
      #
      # Darwin has an independent nixpkgs input so a macOS-specific pin never
      # changes the package set used by Linux hosts and Home Manager profiles.
      darwinConfigurations."Cormacs-MacBook-Air" =
        let
          darwinPkgs = import nixpkgs-darwin {
            system = "aarch64-darwin";
            config.allowUnfree = true;
            overlays = darwinOverlays;
          };
        in
        nix-darwin.lib.darwinSystem {
          specialArgs = { inherit self inputs; };
          modules = [
            { nixpkgs.pkgs = darwinPkgs; }
            ./darwin-configuration.nix
            home-manager-darwin.darwinModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.users.cormacc = import ./home-darwin.nix;
              home-manager.extraSpecialArgs = { inherit inputs; };
            }
            nix-homebrew.darwinModules.nix-homebrew
            {
              nix-homebrew = {
                # Install Homebrew under the default prefix
                enable = true;
                autoMigrate = true;

                # Apple Silicon Only: Also install Homebrew under the default Intel prefix for Rosetta 2
                enableRosetta = true;

                # User owning the Homebrew prefix
                user = "cormacc";

                # Optional: Declarative tap management
                taps = {
                  "homebrew/homebrew-core" = homebrew-core;
                  "homebrew/homebrew-cask" = homebrew-cask;
                };

                # Optional: Enable fully-declarative tap management
                #
                # With mutableTaps disabled, taps can no longer be added imperatively with `brew tap`.
                mutableTaps = false;
              };
            }
            # Optional: Align homebrew taps config with nix-homebrew
            ({config, ...}: {
              homebrew.taps = builtins.attrNames config.nix-homebrew.taps;
            })
          ];
        };
    };

}
