# This is your system's configuration file.
# Use this to configure your system environment (it replaces /etc/nixos/configuration.nix)
{
  pkgs,
  username,
  lib,
  ...
}: {
  # You can import other NixOS modules here
  imports = [
    # If you want to use modules your own flake exports (from modules/nixos):
    # outputs.nixosModules.example

    # Or modules from other flakes (such as nixos-hardware):
    # inputs.hardware.nixosModules.common-cpu-amd
    # inputs.hardware.nixosModules.common-ssd

    # You can also split up your configuration and import pieces of it here:
    ../../../modules/nixos/common.nix

    # Import your generated (nixos-generate-config) hardware configuration
    ./hardware-configuration.nix
  ];

  # Force the system to use the modern 'xe' driver instead of the buggy 'i915'
  boot.initrd.kernelModules = ["xe"];

  boot.kernelParams = [
    "i915.force_probe=!7d55"
    "xe.force_probe=7d55"
    "xe.enable_psr=0" # Disables Panel Self Refresh (fixes pipe calculation errors)
    "xe.enable_panel_replay=0"
    "nvme_core.default_ps_max_latency_us=0" # Disables NVMe APST deep power states - fixes a lost completion interrupt (Intel VMD) that stalled the root mount for ~30s on every boot
    "nvme_core.io_timeout=5" # Safety net: cap any future NVMe completion stall at 5s instead of the 30s default
    "pcie_aspm=off" # Disables PCIe link power management - the other known trigger for the VMD/NVMe lost-completion-interrupt bug
  ];

  # Ensure you are running a modern kernel where the 'xe' driver is highly stable
  boot.kernelPackages = pkgs.linuxPackages_latest;

  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [intel-media-driver intel-ocl intel-vaapi-driver];
  };

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  environment = {
    systemPackages = with pkgs; [
      pinentry-all
      # OBS shit
      vpl-gpu-rt # oneVPL runtime for Arc/Xe/Meteor Lake
      ffmpeg-full # includes oneVPL/QSV replacements
      clamav
    ];
  };
  services.clamav.daemon.enable = true;
  services.dbus.packages = [pkgs.gcr];

  fileSystems."/shared" = {
    # TODO: Change to exFAT
    device = "/dev/nvme0n1p5";
    options = ["nofail" "users" "exec"];
    fsType = "ext4";
  };

  virtualisation.docker = {
    enable = false; # Rootless only - having both running was an unintentional duplicate daemon
    rootless = {
      enable = true;
      setSocketVariable = true;
    };
  };

  # The upstream module only excludes root, so the rootless docker user
  # service also tries (and fails) to start for the sddm greeter's own
  # session, which has no /etc/subuid entry. Restrict it to the real user.
  systemd.user.services.docker.unitConfig.ConditionUser = lib.mkForce username;

  systemd.services."NetworkManager-wait-online".enable = false;

  networking.networkmanager.enable = true;
  networking.networkmanager.plugins = [pkgs.networkmanager-openconnect];

  # Enable bluetooth
  hardware.bluetooth.enable = true;
  # Headset (Sennheiser MOMENTUM 4) multi-profile reconnects were racing and
  # failing with "Device or resource busy" - back off and retry instead.
  hardware.bluetooth.settings.Policy = {
    ReconnectAttempts = 7;
    ReconnectIntervals = "1,2,4,8,16,32,64";
  };

  hardware.enableAllFirmware = true;

  # Enable the X11 windowing system.
  services.xserver.enable = true;

  # OBS shit
  hardware.opengl = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver # new Intel iHD VAAPI driver (required)
    ];
  };

  services.howdy.enable = true;
  services.linux-enable-ir-emitter.enable = true;
  services.howdy.control = "sufficient";
  services.howdy.settings.core.dismiss_lockscreen = true;

  # Enable KDE Plasma Desktop Environment.
  services.desktopManager.plasma6.enable = true;
  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  security = {
    # If enabled, pam_wallet will attempt to automatically unlock the user’s default KDE wallet upon login.
    # If the user has no wallet named “kdewallet”, or the login password does not match their wallet password,
    # KDE will prompt separately after login.
    pam = {
      services = {
        ${username} = {
          kwallet = {
            enable = true;
            package = pkgs.kdePackages.kwallet-pam;
          };
        };

        # Face unlock is "sufficient" so a successful match skips pam_unix entirely,
        # which also skips the pam_unix step pam_kwallet5 relies on to capture the
        # login password and auto-unlock the default KDE wallet. Disable howdy just
        # for the SDDM login path (so the wallet unlocks automatically at session
        # start) while leaving it enabled everywhere else, e.g. the "kde"
        # screen-locker service, where the wallet is already unlocked and fast
        # face unlock has no downside.
        login.howdy.enable = false;
      };
    };
  };

  hardware.asus-numberpad-driver = {
    enable = true;
    layout = "up5401ea";
    wayland = true;
    runtimeDir = "/run/user/1000/";
    waylandDisplay = "wayland-0";
    ignoreWaylandDisplayEnv = false;
  };

  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "no";
    variant = "";
  };

  # services.asus-numberpad-driver = {
  #   enable = true;
  #   layout = "up5401ea";
  #   wayland = true;
  #   config = {
  #     "activation_time" = "0.5";
  #     # More Configuration Options
  #   };
  # };

  # Configure console keymap
  console.keyMap = "no";

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    audio.enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  # Might not need this
  services.openssh.enable = false;

  users.users = {
    ${username} = {
      extraGroups = ["networkmanager" "docker" "i2c" "input" "uinput"];
    };
  };

  # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  system.stateVersion = "24.11";
}
