{
  username,
  hostname,
  inputs,
  outputs,
  lib,
  config,
  pkgs,
  ...
}: {
  nixpkgs = {
    overlays = [
      # Add overlays your own flake exports (from overlays and pkgs dir):
      outputs.overlays.additions
      outputs.overlays.unstable-packages
    ];
    # Configure your nixpkgs instance
    config = {
      allowUnfree = true;
    };
  };

  nix = let
    flakeInputs = lib.filterAttrs (_: lib.isType "flake") inputs;
  in {
    settings = {
      # Enable flakes and new 'nix' command
      experimental-features = ["nix-command" "flakes"];
      # Opinionated: disable global registry
      flake-registry = "";
      # Workaround for https://github.com/NixOS/nix/issues/9574
      nix-path = config.nix.nixPath;
    };
    # Opinionated: disable channels
    channel.enable = false;

    # Opinionated: make flake registry and nix path match flake inputs
    registry = lib.mapAttrs (_: flake: {inherit flake;}) flakeInputs;
    nixPath = lib.mapAttrsToList (n: _: "${n}=flake:${n}") flakeInputs;
  };
  hardware.logitech.wireless.enable = true;

  programs.captive-browser.enable = true;

  services.tailscale.enable = true;

  environment = {
    systemPackages = with pkgs; [
      home-manager
      nixd
      alejandra
    ];
  };

  # Select internationalisation properties.
  i18n = {
    defaultLocale = "en_US.UTF-8";
    extraLocales = ["en_US.UTF-8/UTF-8" "nb_NO.UTF-8/UTF-8"];
  };

  programs.steam = {
    enable = true;
  };

  networking.hostName = hostname;
  networking = {
    nameservers = [ "127.0.0.1" "::1" ];
    # If using NetworkManager:
    networkmanager.dns = "none";
  };

  time.timeZone = "Europe/Oslo";

  services.pcscd.enable = true;

  services.dnscrypt-proxy = {
    enable = true;
    # defaults from
    # https://github.com/DNSCrypt/dnscrypt-proxy/blob/master/dnscrypt-proxy/example-dnscrypt-proxy.toml
    upstreamDefaults = true;
    settings = {
      ipv6_servers = true;
      block_ipv6 = false;
      require_dnssec = true;
      require_nolog = false;
      require_nofilter = true;
    };
  };


  users.users = {
    ${username} = let
      firstChar = lib.toUpper (builtins.substring 0 1 username);
      rest = builtins.substring 1 (builtins.stringLength username) username;
    in {
      description = firstChar + rest;
      isNormalUser = true;
      extraGroups = ["wheel"];
    };
  };
}
