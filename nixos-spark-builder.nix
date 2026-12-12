# Send aarch64-linux builds to the DGX Spark (hosts/spark/). Import on a host
# whose Nix daemon should use it; strix does.
#
# The daemon logs in as nix-ssh, which the Spark limits to the Nix daemon
# (nix.sshServe). The key /root/.ssh/spark-builder stays on the client; its
# public part is in hosts/spark/nix-builder-keys. The Spark caps the memory of
# all its builds (nix-daemon.service MemoryMax), because the resident model
# holds most of its unified memory. See
# design/log/2026-12-11-spark-remote-builder.org.
{ lib, ... }:

let
  hostKey = lib.removeSuffix "\n" (builtins.readFile ./hosts/spark/ssh_host_ed25519_key.pub);
in
{
  nix.distributedBuilds = true;
  # The Spark fetches from its own substituters instead of receiving every
  # input over SSH from the client.
  nix.settings.builders-use-substitutes = true;

  nix.buildMachines = [
    {
      hostName = "spark.internal";
      protocol = "ssh-ng";
      sshUser = "nix-ssh";
      sshKey = "/root/.ssh/spark-builder";
      systems = [ "aarch64-linux" ];
      maxJobs = 4;
      # The Spark's system-features (nix config show, 2026-12-11).
      supportedFeatures = [ "benchmark" "big-parallel" "gccarch-armv8-a" "kvm" "nixos-test" ];
    }
  ];

  # publicHostKey stays null, so the daemon's SSH checks the host key against
  # /etc/ssh/ssh_known_hosts.
  programs.ssh.knownHosts.spark = {
    hostNames = [ "spark.internal" ];
    publicKey = hostKey;
  };
}
