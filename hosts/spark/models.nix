# The model servers on the Spark. Each needs most of the 121 GiB of unified
# memory, so at most one runs. All serve the OpenAI-compatible API on port
# 8000, so that a client keeps one base URL and asks `spark-model status`
# which model it reaches. None starts at boot: `nixos-rebuild switch` would
# otherwise start one beside a server that is already running.
#
# - qwen4: Qwen4 35B-A3B, Hibana fast mode (services.qwen4, spark-recipes).
# - flashnext: Qwen3.8-Flash-Next, Hibana (services.flashnext, spark-recipes).
# - ds41f: DeepSeek V4.1 Flash, vLLM, from the spark-ds41f checkout in
#   ds41fDir, which builds its own image and starts its own memory guard.
# - hyperflare: Qwen4 35B-A3B on Hyperflare, for contexts over qwen4's
#   262,144 tokens. It decodes about two thirds as fast as qwen4; see
#   design/log/2026-12-18-hyperflare-vs-hibana-qwen4-spark.org.
# - glimmer: Muse Glimmer 1.5 30B (Meta, dense, NVFP4) on TensorFold with its
#   DFlash-2 drafter, from MiaAI-Lab/Muse-Glimmer-1.5-DGX-Spark plus our
#   tool-name patch. Did better than qwen4 on our agent coding tasks, but
#   decodes 1.3 to 4.5 times slower. It reads prompts 2 times faster than the
#   vLLM recipe; see
#   design/log/2026-12-20-evaluate-muse-glimmer-1-5-30b-on-the-dgx.org.
#
# `spark-model switch <name>` starts one unit; Conflicts= stops the others
# first. The pi `spark` extension (dotagents) calls it over SSH.
{ config, inputs, lib, pkgs, ... }:

let
  port = 8000;
  units = {
    qwen4 = "podman-qwen4-hibana";
    flashnext = "podman-flashnext-hibana";
    ds41f = "spark-ds41f";
    hyperflare = "spark-hyperflare";
    glimmer = "podman-muse-glimmer";
  };
  unit = name: "${units.${name}}.service";
  names = lib.attrNames units;
  others = name: map unit (lib.filter (m: m != name) names);
  # One ordering edge per pair is enough: systemd orders stop jobs before
  # start jobs, and After= in both directions would be an ordering cycle.
  earlier = name: map unit (lib.filter (m: m < name) names);

  ds41fDir = "/home/cormacc/projects/spark-ds41f";
  # The site overlay for the tp1 shape on this host's 4 KiB kernel and Podman.
  # The checkout does not track it, so it lives here, and the unit copies it
  # into the checkout before each start: bin/spark accepts only a path inside
  # the repository, after it resolves symlinks.
  ds41fOverlay = "config/tp1-4k.local.json";
  ds41fSpark = "${pkgs.python3.interpreter} ${ds41fDir}/bin/spark --cluster-config ${ds41fOverlay}";

  # From our nixpkgs: the dgx-spark pin has no cached aarch64 build, and its
  # GraalVM native-image build fails there.
  bb = "${inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.babashka-unwrapped}/bin/bb";
  systemctl = "${config.systemd.package}/bin/systemctl";

  flare = pkgs.callPackage ./flare.nix { };
  # The prepared core (JMNI-Labs/Qwen4-35B-A3B-FLARE, revision gb10-tp1)
  # is not in the store: it is 31.4 GiB, and flare keeps it in
  # ~/.cache/flare/cores. Fetch it once as cormacc with
  #   flare download JMNI-Labs/Qwen4-35B-A3B-FLARE@gb10-tp1 \
  #     --publisher-keys <this directory>/hyperflare/jmni-publisher.json
  # The key's fingerprint (db3c7645...d44d) is the one in the model card.
  flareKey = "db3c7645da6e0e04b4ca6dcc031286f476827d15d58b461d6db522f966f2d44d";
  # The recipe pins TensorFold 7436b454 and patches it for this model on
  # GB10; its zig/Dockerfile builds the engine. Unpatched TensorFold 1.4.10
  # read prompts 4 times slower and refused the checkpoint's FP8 vision tower.
  glimmerSrc = pkgs.fetchFromGitHub {
    owner = "MiaAI-Lab";
    repo = "Muse-Glimmer-1.5-DGX-Spark";
    rev = "85b03b3de0be1b654b8d3e230f13cfd498602576";
    hash = "sha256-QGY5qK4qOAcE+SYMOGoX1jog9D0hxhU3VwDhRALG6dw=";
  };
  # Our patch maps a doubled tool name (bash.bash) to the tool, as vLLM does;
  # without it 30 % of first-turn tool calls came back as answer text.
  # TensorFold 24681b2cc (in 1.4.10) fixes the doubled case upstream.
  glimmerContext = pkgs.runCommand "glimmer-tensorfold-context" { } ''
    cp -r ${glimmerSrc}/zig $out
    chmod -R u+w $out
    cp ${./glimmer/0002-muse-recipient-tool-name-binding.patch} $out/patches-upstream/0002-muse-recipient-tool-name-binding.patch
  '';
  # A new context gets a new tag, so the build unit rebuilds the image.
  glimmerImage = "localhost/glimmer-tensorfold:${builtins.substring 0 12 (builtins.hashString "sha256" "${glimmerContext}")}";
  # The checkpoints are not in the store (17.4 GB and 1.9 GB). Fetch them
  # once as cormacc, at the revisions the recipe's start.sh also fetches,
  # with tonyd2wild/Muse-Glimmer-1.5-30B-NVFP4-DGX-Spark's
  #   MODELS=~/models/muse-glimmer-1.5 tools/download.sh
  # (needs `hf`: nix shell nixpkgs#python3Packages.huggingface-hub), which
  # also checks each file's size and sha256.
  glimmerModels = "/home/cormacc/models/muse-glimmer-1.5";

  edn = "{" + lib.concatStringsSep " " (lib.mapAttrsToList (n: _: ''"${n}" "${unit n}"'') units) + "}";
  spark-model = pkgs.writeScriptBin "spark-model" ''
    #!${bb}
    (def models (into (sorted-map) ${edn}))
    (def systemctl "${systemctl}")
    (def sudo "/run/wrappers/bin/sudo")
    ${builtins.readFile ./spark-model.clj}
  '';
in
{
  services.qwen4 = {
    enable = true;
    # Hibana decodes 1.6-1.8 times faster than "standard" (vLLM) with a
    # small quality cost; see the spark-recipes README.
    mode = "fast";
    inherit port;
    openFirewall = true;
  };
  # spark-recipes pins autoStart = true for Qwen4.
  virtualisation.oci-containers.containers.qwen4-hibana.autoStart = lib.mkForce false;

  services.flashnext = {
    enable = true;
    autoStart = false;
    inherit port;
    openFirewall = true;
  };

  # The Docker branch of the recipe's start.sh with its defaults: 8 streams,
  # FP8 KV, the 63-node DFlash-2 tree and the recipe's chat template. No API
  # key, as for the other models here.
  virtualisation.oci-containers.containers.muse-glimmer = {
    image = glimmerImage;
    pull = "never";
    autoStart = false;
    devices = [ "nvidia.com/gpu=all" ];
    volumes = [
      "${glimmerModels}/NVFP4:/model:ro"
      "${glimmerModels}/NVFP4-assistant:/drafter:ro"
      "${glimmerSrc}/scripts/chat_template.jinja:/run/tensorfold/chat_template.jinja:ro"
    ];
    environment = {
      TENSORFOLD_NO_LIVE = "1";
      TENSORFOLD_ALLOW_OPEN_LAN = "1";
      TF_MEMPOOL_WARM_MIB = "14336";
      TF_MG_KV_FP8 = "1";
      TF_MG_BUCKET_SNAP = "1";
      TF_QMMF_PDL = "1";
      TF_MG_DF2_NODES = "63";
      TF_MG_DF2_SHARED_CAP = "15";
      TF_MG_DF2_C4_CAP = "7";
      TF_MG_DF2_CHILDREN = "6";
      TF_MG_DF2_TAU = "1.6";
      TF_MG_DF2_GPU_SELECT = "1";
      TF_SSE_PACE = "1";
      MALLOC_ARENA_MAX = "2";
      MALLOC_MMAP_THRESHOLD_ = "131072";
      MALLOC_TRIM_THRESHOLD_ = "131072";
    };
    extraOptions = [ "--init" "--ipc=host" "--network=host" "--ulimit=memlock=-1" "--ulimit=stack=67108864" "--cap-add=IPC_LOCK" ];
    cmd = [
      "tensorfold-native" "serve" "/model"
      "--drafter" "/drafter"
      "--chat-template" "/run/tensorfold/chat_template.jinja"
      "--host" "0.0.0.0" "--port" (toString port)
      "--context" "1048576" "--name" "muse-glimmer-1.5-30b" "--parallel" "8"
      "--max-tokens" "262144"
      "--vision" "--vision-max-images" "50" "--vision-image-tokens" "65536"
      "--vision-video-tokens" "32768" "--vision-max-image-bytes" "67108864"
      "--no-update-check"
    ];
  };

  # cluster start waits until the API answers (about 2 minutes, 24 or more
  # after an image change, while the JIT cache fills), so the unit is
  # "activating" until the model is ready. The recipe keeps a stopped
  # container for inspection, hence --replace. ExecStopPost, not ExecStop,
  # so that a stop during start-up also removes the container and the guard.
  # Conflicts= and the ordering edges come from the units map below; add a
  # model there to stop the others and wait for them before it starts.
  systemd.services = lib.mkMerge [
    (lib.mapAttrs' (name: svc:
      lib.nameValuePair svc {
        conflicts = others name;
        after = earlier name;
      }) units)
    {
      spark-ds41f = {
        description = "DeepSeek V4.1 Flash (spark-ds41f, tp1)";
        # sshd and the Podman socket: the stop at shutdown still needs both.
        after = [ "network-online.target" "sshd.service" "podman.socket" ];
        wants = [ "network-online.target" ];
        # The recipe runs ssh, docker, sudo, bash and python3 from PATH, as from
        # a login shell.
        environment.PATH = lib.mkForce "/run/wrappers/bin:/run/current-system/sw/bin";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          # The recipe drives Docker (rootful Podman) over SSH to this host as
          # cormacc and arms its memory guard with sudo.
          User = "cormacc";
          Group = "users";
          Environment = [ "HOME=/home/cormacc" ];
          WorkingDirectory = ds41fDir;
          ExecStartPre = "${pkgs.coreutils}/bin/install -m 0644 ${./ds41f/tp1-4k.local.json} ${ds41fDir}/${ds41fOverlay}";
          ExecStart = "${ds41fSpark} cluster start --apply --replace";
          ExecStopPost = "${ds41fSpark} cluster stop --apply";
          TimeoutStartSec = "infinity";
          TimeoutStopSec = "5min";
        };
      };

      spark-hyperflare = {
        description = "Qwen4 35B-A3B on Hyperflare (JMNI-Labs gb10-tp1 core)";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        serviceConfig = {
          User = "cormacc";
          Group = "users";
          Environment = [ "HOME=/home/cormacc" ];
          # A distinct served name lets a client tell it from qwen4, which
          # serves the same model ID. --memory-limit caps the KV cache,
          # which otherwise takes all free memory (73 GiB). The limit covers
          # the 35.5 GiB that flare loads; 48G gave 1,110,016 KV tokens, so
          # 60G gives about two full 1,048,576-token contexts.
          ExecStart = lib.escapeShellArgs [
            (lib.getExe flare) "run" "Qwen4-35B-A3B" "--offline"
            "--served-model-name" "Qwen4-35B-A3B-flare"
            "--embedding-table-storage" "ram"
            "--memory-limit" "60G"
            "--host" "0.0.0.0" "--port" (toString port) "--no-advertise"
            "--publisher-keys" "${./hyperflare/jmni-publisher.json}"
            "--dangerously-accept-publisher" "JMNI-Labs"
            "--dangerously-approve-key" flareKey
          ];
          TimeoutStopSec = "1min";
        };
      };

      # The first start after a change to glimmerContext builds the image
      # (15-19 minutes on the Spark: CUDA kernels and xgrammar). Conflicts= on the
      # container has stopped the other models by then, which leaves memory
      # for the build's 16 GB peak.
      podman-muse-glimmer = {
        requires = [ "glimmer-tensorfold-image.service" ];
        after = [ "glimmer-tensorfold-image.service" ];
      };
      glimmer-tensorfold-image = {
        description = "Build the TensorFold image for Muse Glimmer when it is missing";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = [ config.virtualisation.podman.package ];
        script = ''
          podman image exists ${glimmerImage} || \
            podman build -t ${glimmerImage} --build-arg SM=121 --build-arg IMAGE_HASH=${glimmerImage} ${glimmerContext}
        '';
        serviceConfig = {
          Type = "oneshot";
          TimeoutStartSec = "infinity";
        };
      };

      # The recipe watchdogs restart their unit after two 503s from /health on
      # the port, which another model now answers. Run each only while its own
      # unit is active.
      qwen4-hibana-watchdog.serviceConfig.ExecCondition = "${systemctl} is-active --quiet ${unit "qwen4"}";
      flashnext-watchdog.serviceConfig.ExecCondition = "${systemctl} is-active --quiet ${unit "flashnext"}";
    }
  ];

  environment.systemPackages = [ spark-model flare ];
}
