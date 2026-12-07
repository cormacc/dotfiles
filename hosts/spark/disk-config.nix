# disko layout for the DGX Spark's NVMe, used by nixos-anywhere to partition
# and format the disk, and by NixOS to generate fileSystems/swapDevices.
#
# Copied from upstream nixos-dgx-spark (nixos-anywhere/disk-config.nix at the
# rev in flake.lock) rather than imported from the input: disko derives the
# partition labels that /etc/fstab mounts from this attrset, so an upstream
# layout change after install must not silently change a running host.
# The whole disk is NixOS: DGX OS is wiped (see the change-record decision).
{ lib, ... }:

{
  disko.devices = {
    disk.main = {
      # nixos-anywhere can override this with `--disk main <device>`.
      device = lib.mkDefault "/dev/nvme0n1";
      type = "disk";
      content = {
        type = "gpt";
        partitions = {
          esp = {
            size = "512M";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
            };
          };
          swap = {
            size = "2G";
            content = {
              type = "swap";
            };
          };
          root = {
            size = "100%";
            content = {
              type = "filesystem";
              format = "ext4";
              mountpoint = "/";
            };
          };
        };
      };
    };
  };
}
