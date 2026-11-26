# Declarative disk layout for the Linux root partition only.
#
# This disk is dual-boot with Windows. Every other partition on
# /dev/nvme0n1 (EFI System /boot, Windows C:, recovery partitions,
# /games) is left completely alone: disko only ever touches the exact
# block device given below, and only runs sgdisk/parted when
# content.type is "gpt" or "table" -- neither is used here, so the
# partition table itself is never rewritten.
#
# This targets the existing root partition (currently ext4) by its
# PARTUUID, which is stable even if partitions are renumbered:
#   nvme0n1p6  250G  root  PARTUUID=90543b20-c09a-4b75-9782-b4a98d4e4c5e
{
  disko.devices = {
    disk = {
      root = {
        type = "disk";
        device = "/dev/disk/by-partuuid/90543b20-c09a-4b75-9782-b4a98d4e4c5e";
        content = {
          type = "luks";
          name = "cryptroot";
          settings = {
            allowDiscards = true;
            crypttabExtraOpts = ["tpm2-device=auto"];
          };
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
