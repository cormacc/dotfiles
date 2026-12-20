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

      # The recipe watchdogs restart their unit after two 503s from /health on
      # the port, which another model now answers. Run each only while its own
      # unit is active.
      qwen4-hibana-watchdog.serviceConfig.ExecCondition = "${systemctl} is-active --quiet ${unit "qwen4"}";
      flashnext-watchdog.serviceConfig.ExecCondition = "${systemctl} is-active --quiet ${unit "flashnext"}";
    }
  ];

  environment.systemPackages = [ spark-model ];
}
