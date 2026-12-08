# Qwen4 server: prestonlogan/Qwen4-35B-Single-DGX-Spark "standard mode"
# (vLLM, RadixArk NVFP4 checkpoint, DFlash2 speculative decoding, online
# NVFP4/FP8 weight quantisation, Marlin MoE) under Podman. Measured on this
# Spark on 8 December 2026: 96-99 tok/s decode and ~4,900 tok/s prefill for
# one request, against 47 tok/s for the earlier sambit9238 recipe and 72 tok/s
# for Lemonade (hosts/spark/lemonade/README.md).
#
# The recipe's tools/ directory (serve.sh maps the variables below to `vllm
# serve` flags; apply_dflash2_taps.py patches vLLM in the container for
# DFlash2) is fetched at a pinned commit and mounted read-only. The upstream
# repository has no licence file; it is fetched, not copied into this one.
#
# The vLLM in the dgx-spark nixpkgs pin has no qwen4_moe support, so this
# stays a container until services.vllm.instances can serve the model.
{ config, lib, pkgs, ... }:

let
  port = 8000;
  stateDir = "/var/lib/vllm-qwen4";
  image = "docker.io/vllm/vllm-openai@sha256:d835af2c76ac370346ada7d8e8e61152fbf0a401b03f7732be3039fb49951d67";

  recipe = pkgs.fetchFromGitHub {
    owner = "prestonlogan";
    repo = "Qwen4-35B-Single-DGX-Spark";
    rev = "21c7c3ddf737ff177b3b2c6b9d38e1d24e6094e6"; # v1.7.0
    hash = "sha256-tQVs1/r1ZkukvXnSYBI9GJa5kCf2O3+5aOmUgBVcdA4=";
  };

  # The recipe runs code from both repositories under --trust-remote-code:
  # pin them.
  model = "RadixArk/Qwen4-35B-A3B-NVFP4";
  modelRevision = "7d83fac3c8f038eebf69d6373e332853fb5001a7";
  drafter = "RadixArk/Qwen4-35B-A3B-Dflash2";
  drafterRevision = "cb9d9b21871526620506c9a6fb4d3f5ffff1bdc7";

  snapshot = repo: rev:
    "/root/.cache/huggingface/hub/models--${lib.replaceStrings [ "/" ] [ "--" ] repo}/snapshots/${rev}";

  # serve.sh serves MODEL_PATH when it holds a config.json. Otherwise it
  # passes --revision before the model name, which `vllm serve` rejects, so
  # the snapshots must be in the cache before the server starts.
  prefetch = pkgs.writeShellScript "vllm-qwen4-prefetch" ''
    set -eu
    host_cache=${stateDir}/cache
    have() { [ -f "$host_cache''${1#/root/.cache}/config.json" ]; }
    if have ${snapshot model modelRevision} && have ${snapshot drafter drafterRevision}; then
      exit 0
    fi
    ${lib.getExe config.virtualisation.podman.package} run --rm \
      --entrypoint python3 -v "$host_cache:/root/.cache" ${image} -c '
    from huggingface_hub import snapshot_download as s
    s("${model}", revision="${modelRevision}")
    s("${drafter}", revision="${drafterRevision}")'
  '';

  # The recipe's start.sh drops the page cache before the load: on the GB10's
  # unified memory, weight loading plus page cache has driven MemFree low
  # enough to freeze a host while MemAvailable still looked fine.
  dropCaches = pkgs.writeShellScript "vllm-qwen4-drop-caches" ''
    sync
    echo 3 > /proc/sys/vm/drop_caches
  '';
in
{
  virtualisation.oci-containers = {
    backend = "podman";
    containers.vllm-qwen4 = {
      inherit image;
      autoStart = true;
      # Host networking, as in the recipe: the NixOS firewall then governs
      # the port. A published port (-p) is DNATed past the INPUT chain, so it
      # would be open whatever the firewall says.
      networks = [ "host" ];
      # CDI device from hardware.nvidia-container-toolkit.
      devices = [ "nvidia.com/gpu=all" ];
      extraOptions = [
        "--ipc=host"
        "--init"
        "--ulimit=memlock=-1"
        "--ulimit=stack=67108864"
      ];
      entrypoint = "bash";
      cmd = [ "/tools/serve.sh" ];
      # Hugging Face downloads and the vLLM, FlashInfer and Triton compile
      # caches survive a container replacement or an image change.
      volumes = [
        "${recipe}/tools:/tools:ro"
        "${stateDir}/cache:/root/.cache"
        "${stateDir}/triton:/root/.triton"
      ];
      # The recipe's compose.yaml defaults. The recipe caps the memory
      # utilisation at 0.68 on the GB10; vLLM then holds ~73 GB.
      environment = {
        PYTHONUNBUFFERED = "1";
        PYTHONIOENCODING = "UTF-8";
        MODEL_ID = model;
        MODEL_REVISION = modelRevision;
        MODEL_PATH = snapshot model modelRevision;
        DFLASH_MODEL_ID = drafter;
        DFLASH_MODEL_REVISION = drafterRevision;
        DFLASH_MODEL_PATH = snapshot drafter drafterRevision;
        GDN_FP8 = "0";
        SERVED_MODEL_NAME = "Qwen4-35B-A3B";
        HOST = "0.0.0.0";
        PORT = toString port;
        GPU_MEMORY_UTILIZATION = "0.60";
        MAX_MODEL_LEN = "262144";
        KV_CACHE_DTYPE = "auto";
        INDEXER_KV_DTYPE = "bf16";
        # Keeps the 20.5 GB n-gram embedding table out of GPU memory. It
        # needs file-backed weights, so --safetensors-load-strategy eager
        # (used by the earlier recipe) cannot be added.
        ENGRAM_DISK_OFFLOAD = "true";
        DISABLE_FLASHINFER_AUTOTUNE = "1";
        ENABLE_PREFIX_CACHING = "1";
        MOE_BACKEND = "marlin";
        HF_HUB_OFFLINE = "0";
        VLLM_USE_RUST_FRONTEND = "1";
        VLLM_MARLIN_USE_ATOMIC_ADD = "1";
      };
    };
  };

  systemd.tmpfiles.rules = [
    "d ${stateDir}/cache 0750 root root -"
    "d ${stateDir}/triton 0750 root root -"
  ];

  # The CDI spec that `--device nvidia.com/gpu=all` resolves is generated at
  # boot. (The oci-containers module already orders the unit after
  # network-online.target for the image pull.)
  systemd.services.podman-vllm-qwen4 = {
    after = [ "nvidia-container-toolkit-cdi-generator.service" ];
    requires = [ "nvidia-container-toolkit-cdi-generator.service" ];
    # A first start downloads ~45 GB here; the oci-containers module already
    # sets TimeoutStartSec = 0.
    serviceConfig.ExecStartPre = [ "${prefetch}" "${dropCaches}" ];
  };

  # OpenAI-compatible API on the LAN. The DGX Dashboard (11000) stays on
  # localhost: no firewall port.
  networking.firewall.allowedTCPPorts = [ port ];
}
