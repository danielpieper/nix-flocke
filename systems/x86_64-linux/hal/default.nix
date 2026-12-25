{
  pkgs,
  lib,
  inputs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./disks.nix
  ];

  environment.systemPackages = with pkgs; [ ffmpeg ];

  system.impermanence.enable = true;

  roles = {
    server.enable = true;
  };

  services.flocke = {
    caddy.enable = true;
    nfs.enable = true;
    jellyfin.enable = true;
    navidrome.enable = true;
    postgresql.enable = true;
    monitoring.enable_exporter = true;
    restic = {
      enable = true;
      excludes = [
        "var/lib/docker"
        "var/lib/containers"
        "var/lib/arr"
        "jellyfin/metadata"
        "jellyfin/transcodes"
        # Server install is re-downloaded by steamcmd; keep only the saves
        "var/lib/satisfactory/*"
        "!var/lib/satisfactory/.config"
      ];
    };
    arr.enable = false;
    avahi.enable = true;
    evitts.enable = false;
    satisfactory.enable = false;
    valheim = {
      enable = true;
      modifiers.deathpenalty = "casual";
      inherit (inputs.nix-secrets.valheim) adminList permittedList;
    };
    t3code = {
      enable = true;
      address = inputs.nix-secrets.networking.tailscale.hosts.hal;
      wakeTargets = { inherit (inputs.nix-secrets.networking.wakeOnLan) skynet; };
    };
  };

  boot = {
    supportedFilesystems = lib.mkForce [ "btrfs" ];
    kernelPackages = pkgs.linuxPackages_latest;
    resumeDevice = "/dev/disk/by-label/nixos";
  };

  system.stateVersion = "23.11";
}
