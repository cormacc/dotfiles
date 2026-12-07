# NVIDIA DGX Spark (GB10, aarch64-linux). File systems and swap come from
# disk-config.nix (disko); the GPU, kernel and driver come from the upstream
# hardware.dgx-spark module. The initrd modules follow the upstream template
# (templates/dgx-spark/hardware-configuration.nix); confirm them against
# `nixos-generate-config --show-hardware-config --no-filesystems` on the
# installer if the first boot cannot find the root disk.
{ lib, modulesPath, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "usb_storage"
    "usbhid"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ ];
  boot.extraModulePackages = [ ];

  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
