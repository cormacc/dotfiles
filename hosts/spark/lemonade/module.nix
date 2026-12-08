# Exploratory NixOS module for Lemonade server (lemond) on the DGX Spark.
#
# Written in the style of graham33/nixos-dgx-spark modules/vllm.nix, so that
# it can move there as modules/lemonade.nix with the package in
# ./default.nix. It sets no dotfiles-specific values; hosts/spark sets those.
#
# On each start, lemond merges $XDG_CONFIG_HOME/lemonade/config.json over its
# defaults, which include the file at LEMONADE_DEFAULTS_PATH. config.json
# exists only after the web UI or a config migration saves it, and its values
# then win. A pre-start step therefore merges the declared settings over an
# existing config.json, so that a change to `settings` takes effect on the
# next restart while values that the web UI saved for undeclared keys survive.
{ config, lib, pkgs, ... }:

let
  cfg = config.services.lemonade;
  json = pkgs.formats.json { };

  # The declared llama.cpp engine replaces lemond's download of a prebuilt
  # one: the upstream arm64 CUDA tarballs are glibc binaries that NixOS cannot
  # run unpatched.
  declared = lib.recursiveUpdate
    ({
      inherit (cfg) host port;
      llamacpp = {
        backend = "cuda";
        cuda_bin = lib.getExe' cfg.llamaCppPackage "llama-server";
      };
    } // lib.optionalAttrs (cfg.allowedOrigins != [ ]) {
      # lemond treats the LEMONADE_ALLOWED_ORIGINS variable as deprecated and
      # copies it into config.json only while the key is empty, so a change to
      # the variable would not reach an existing config. Set the key instead.
      allowed_origins = lib.concatStringsSep "," cfg.allowedOrigins;
    })
    cfg.settings;

  defaultsFile = json.generate "lemonade-defaults.json" declared;

  stateDir = "/var/lib/lemonade";
  configDir = "${stateDir}/config/lemonade";

  reconcile = pkgs.writeShellApplication {
    name = "lemond-reconcile-config";
    runtimeInputs = [ pkgs.jq pkgs.coreutils ];
    text = ''
      mkdir -p ${configDir}
      config=${configDir}/config.json
      [ -f "$config" ] || exit 0
      tmp=$(mktemp "$config.XXXXXX")
      if jq -s '.[0] * .[1]' "$config" ${defaultsFile} >"$tmp"; then
        chmod --reference="$config" "$tmp"
        mv "$tmp" "$config"
      else
        rm -f "$tmp"
        echo "lemond: $config is unreadable, leaving it untouched" >&2
      fi
    '';
  };
in
{
  options.services.lemonade = {
    enable = lib.mkEnableOption "Lemonade server (lemond), an OpenAI-compatible local AI server";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./. { };
      defaultText = lib.literalExpression "pkgs.callPackage ./. { }";
      description = "The Lemonade server package.";
    };

    llamaCppPackage = lib.mkOption {
      type = lib.types.package;
      default = pkgs.llama-cpp;
      defaultText = lib.literalExpression "pkgs.llama-cpp";
      description = ''
        llama.cpp build whose llama-server lemond runs as its CUDA engine.
        With nixpkgs.config.cudaSupport (set by hardware.dgx-spark), the
        default is the CUDA build.
      '';
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "localhost";
      description = "Address that lemond binds to.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 13305;
      description = "Port for the OpenAI-compatible API and the web UI.";
    };

    allowedOrigins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "http://spark.local:13305" ];
      description = ''
        Browser origins that may call lemond, written to the allowed_origins
        config key. Loopback origins and clients that send no Origin header
        are always allowed. A non-empty list replaces lemond's same-origin
        check, so list each address that the web UI is opened from. The empty
        list leaves the key as lemond or its web UI last saved it.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open `port` in the firewall.";
    };

    settings = lib.mkOption {
      type = json.type;
      default = { };
      example = { global_timeout = 3600; max_loaded_models = 2; };
      description = ''
        Keys merged into lemond's config.json on each start. See
        share/lemonade/defaults.json in the package for the key set.
      '';
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        File with secrets for lemond, such as HF_TOKEN or LEMONADE_API_KEY.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.lemonade = {
      isSystemUser = true;
      group = "lemonade";
      home = stateDir;
      extraGroups = [ "video" "render" ];
    };
    users.groups.lemonade = { };

    systemd.services.lemond = {
      description = "Lemonade Server";
      documentation = [ "https://lemonade-server.ai/docs/" ];
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      # lemond finds the GPU and its compute capability with nvidia-smi.
      path = [ config.hardware.nvidia.package.bin ];

      environment = {
        HOME = stateDir;
        XDG_CONFIG_HOME = "${stateDir}/config";
        LEMONADE_CACHE_DIR = "${stateDir}/cache";
        HF_HOME = "${stateDir}/huggingface";
        LEMONADE_DEFAULTS_PATH = "${defaultsFile}";
      };

      serviceConfig = {
        Type = "simple";
        User = "lemonade";
        Group = "lemonade";
        StateDirectory = "lemonade";
        StateDirectoryMode = "0750";
        WorkingDirectory = stateDir;
        EnvironmentFile = lib.optional (cfg.environmentFile != null) cfg.environmentFile;
        ExecStartPre = lib.getExe reconcile;
        ExecStart = lib.getExe' cfg.package "lemond";
        ExecReload = "${pkgs.coreutils}/bin/kill -HUP $MAINPID";
        Restart = "on-failure";
        RestartSec = "5s";
        KillSignal = "SIGINT";
        ProtectSystem = "full";
        ProtectHome = true;
        PrivateTmp = true;
        NoNewPrivileges = true;
        RestrictRealtime = true;
        LockPersonality = true;
      };
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];
  };
}
