# Nixos-config

Flake-based NixOS + home-manager configuration for two hosts:

- `workstation` — root is LUKS-encrypted (TPM2-backed unlock), dual-boots Windows.
- `ultrapad` — standard single-disk install.

## Updating an already-installed host

```sh
sudo nixos-rebuild switch --flake .#<hostname>
```

Run this from a checkout of this repo on the host itself. This is safe on both
hosts for config/package changes — it does **not** touch partitioning.

## Installing `ultrapad` (or any new/standard host)

1. Boot a NixOS installer ISO, partition and format the disk as you like,
   mount it at `/mnt`.
2. Generate hardware config: `nixos-generate-config --root /mnt`, then copy
   the resulting `/mnt/etc/nixos/hardware-configuration.nix` into
   `hosts/<hostname>/nixos/hardware-configuration.nix` in this repo (or write
   a new host directory following the existing `ultrapad`/`workstation`
   layout, and register it in `flake.nix`).
3. `sudo nixos-install --root /mnt --flake '.#<hostname>'`
4. Set the user password when prompted, reboot.

## Installing `workstation` (LUKS root, dual-boot with Windows)

`workstation`'s disk layout is **not** fully disko-managed — only the Linux
root partition is. Windows (EFI System partition, C:, recovery partitions)
and `/games` are declared nowhere in this config and are never touched by
disko or nixos-install. See [`hosts/workstation/nixos/disko.nix`](hosts/workstation/nixos/disko.nix)
for exactly what's in scope: the existing root partition, referenced by its
stable PARTUUID, reformatted as LUKS2 + ext4.

**This is a reinstall, not a rebuild.** Do not run `nixos-rebuild switch`
against this flake from the currently-running workstation — `/dev/mapper/cryptroot`
doesn't exist until the steps below create it, and switching early will break
your next boot. Only run these steps from a live USB.

1. **Back up** anything under `/home` (or elsewhere on the root partition)
   that you care about — the root partition gets wiped and reformatted.
2. Boot a NixOS live ISO on the workstation.
3. Clone/pull this repo onto the live system (e.g. `nix-shell -p git --run "git clone <repo-url> repo"`).
4. Format just the root partition as LUKS + ext4, leaving every other
   partition on the disk untouched:
   ```sh
   sudo nix --extra-experimental-features "nix-command flakes" run github:nix-community/disko -- \
     --mode disko --flake './repo#workstation'
   ```
   You'll be prompted to set a LUKS passphrase — this is the fallback
   unlock method and the one you'll use until TPM2 enrollment (step 6).
5. Install:
   ```sh
   sudo nixos-install --root /mnt --flake './repo#workstation'
   ```
   Set the user password when prompted, then reboot into the new system.
   Windows should still appear in the boot menu — the EFI partition it
   shares with NixOS was never touched.
6. **Enroll the TPM** (must happen after a real boot on the real hardware —
   the PCR values measured during the live-install chroot don't match the
   final boot chain, so this can't be scripted into step 4):
   ```sh
   sudo systemd-cryptenroll --tpm2-device=auto /dev/disk/by-partuuid/90543b20-c09a-4b75-9782-b4a98d4e4c5e
   ```
   After this, boot should unlock silently via TPM2; the LUKS passphrase from
   step 4 remains as a fallback if the TPM/PCRs ever don't match (e.g. after
   a firmware update).

### Recovering if TPM unlock stops working

If a BIOS/firmware update changes the measured PCRs, boot will fall back to
prompting for the LUKS passphrase from step 4. Re-enroll with the same
`systemd-cryptenroll` command from step 6 once booted.
