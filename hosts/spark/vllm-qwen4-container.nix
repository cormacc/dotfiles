# Interim Qwen4 server: vLLM's dedicated qwen4 image under Podman, because the
# vLLM in the dgx-spark nixpkgs pin (0.34.0) has no qwen4_moe support. Replace
# with services.vllm.instances once it does (change-record plan task "Move
# Qwen4 serving to the native upstream vLLM module"), and delete this file.
#
# Recipe: model card sambit9238/Qwen4-35B-A3B-NVFP4, section "Usage (vLLM)",
# validated on a DGX Spark with this image. The stock image has no
# NVFP4-KV kernel for the GB10 (SM 12.1), hence --kv-cache-dtype fp8.
{ ... }:

let
  port = 8000;
  stateDir = "/var/lib/vllm-qwen4";
  model = "sambit9238/Qwen4-35B-A3B-NVFP4";
  # The model repository runs code under --trust-remote-code: pin it.
  modelRevision = "04880905661d6feb572acc6b9d1c1f5e7d882e2f";
in
{
  virtualisation.oci-containers = {
    backend = "podman";
    containers.vllm-qwen4 = {
      # vllm/vllm-openai:qwen4-arm64-cu132, built 2026-12-03 (vLLM commit
      # f247de72), referenced by digest alone so that a moved tag cannot
      # change it.
      image = "docker.io/vllm/vllm-openai@sha256:d835af2c76ac370346ada7d8e8e61152fbf0a401b03f7732be3039fb49951d67";
      autoStart = true;
      # Host networking, as in the model card: the NixOS firewall then
      # governs the port. A published port (-p) is DNATed past the INPUT
      # chain, so it would be open whatever the firewall says.
      networks = [ "host" ];
      # CDI device from hardware.nvidia-container-toolkit.
      devices = [ "nvidia.com/gpu=all" ];
      extraOptions = [
        "--ipc=host"
        "--ulimit=memlock=-1"
        "--ulimit=stack=67108864"
      ];
      # Hugging Face downloads, and vLLM and FlashInfer compile caches,
      # survive a container replacement or an image change.
      volumes = [ "${stateDir}/cache:/root/.cache" ];
      # The image entrypoint is `vllm serve`.
      cmd = [
        model
        "--revision" modelRevision
        "--host" "0.0.0.0"
        "--port" (toString port)
        "--trust-remote-code"
        # Above the model card's tested 32768 (its needle test passes to
        # ~30k only). vLLM sizes the KV cache from the memory free at start:
        # 1.07M and 1.74M tokens were measured, i.e. four to six requests of
        # this length at once.
        "--max-model-len" "262144"
        "--max-num-seqs" "8"
        # The model card's tested value; the 20.5 GB n-gram table in host
        # RAM comes out of the same unified memory.
        "--gpu-memory-utilization" "0.8"
        "--kv-cache-dtype" "fp8"
        "--enable-prefix-caching"
        "--enable-auto-tool-choice"
        "--tool-call-parser" "qwen4"
        "--reasoning-parser" "qwen4"
        # The R620 driver runs in CDMM mode, where copies from memory-mapped
        # safetensors to the GPU crawl (upstream README, "Known effect: slow
        # copies from memory-mapped safetensors").
        "--safetensors-load-strategy" "eager"
      ];
    };
  };

  systemd.tmpfiles.rules = [ "d ${stateDir}/cache 0750 root root -" ];

  # The CDI spec that `--device nvidia.com/gpu=all` resolves is generated at
  # boot. (The oci-containers module already orders the unit after
  # network-online.target for the image pull.)
  systemd.services.podman-vllm-qwen4 = {
    after = [ "nvidia-container-toolkit-cdi-generator.service" ];
    requires = [ "nvidia-container-toolkit-cdi-generator.service" ];
  };

  # OpenAI-compatible API on the LAN. The DGX Dashboard (11000) stays on
  # localhost: no firewall port.
  networking.firewall.allowedTCPPorts = [ port ];
}
