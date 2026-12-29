# The MooseFS cluster mounted on /mnt/mfs.
{ config, lib, ... }:
{
  options.dotfiles.moosefsClient.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      Whether to mount the MooseFS cluster on /mnt/mfs. Turn it off on a host
      that must not reach the family data, such as an internet-facing one.
    '';
  };

  config = lib.mkIf config.dotfiles.moosefsClient.enable {
    services.moosefs.client.enable = true;
    fileSystems."/mnt/mfs" = {
      device = "mfsmaster:/";
      fsType = "moosefs";
      options = [
        "nofail" # Prevent system from failing if this drive doesn't mount
        "_netdev"
      ];
    };
  };
}
