{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
with lib;
let
  cfg = config.services.flocke.t3code;
  domain = inputs.nix-secrets.homelabDomain;
  home = "/home/${cfg.user}";
  sshKey = "${home}/.ssh/forgejo_ed25519";

  package = pkgs.t3code.override {
    enableClaude = true;
    enableCodex = false;
  };

  # Sends the magic packet, then waits for T3 rather than for ping: the network
  # is up a while before the server accepts tasks.
  mkWake =
    name: target:
    pkgs.writeShellApplication {
      name = "wake-${name}";
      runtimeInputs = with pkgs; [
        coreutils
        wakeonlan
      ];
      text = ''
        up() { timeout 2 bash -c '</dev/tcp/${target.host}/${toString cfg.port}' 2>/dev/null; }

        for attempt in $(seq 1 60); do
          if up; then
            echo "${name} is up"
            exit 0
          fi
          if [ $((attempt % 15)) -eq 1 ]; then
            wakeonlan -i ${target.broadcast} ${target.mac} >/dev/null
          fi
          sleep 1
        done
        echo "${name} did not answer on port ${toString cfg.port}" >&2
        exit 1
      '';
    };
in
{
  options.services.flocke.t3code = {
    enable = mkEnableOption "Enable the headless T3 Code server, reachable over the tailnet only";

    user = mkOption {
      type = types.str;
      default = "t3";
      description = ''
        Account the server and its agents run as. Agents run arbitrary commands,
        so it is deliberately neither in wheel nor a trusted nix user
      '';
    };

    address = mkOption {
      type = types.str;
      description = ''
        Tailnet address to listen on. `t3 pair` puts the listening address in its
        QR code; on a wildcard it picks the LAN one, which the firewall blocks
      '';
    };

    port = mkOption {
      type = types.port;
      default = 3773;
      description = "Port for the T3 Code server";
    };

    wakeTargets = mkOption {
      default = { };
      description = "Machines to provide a `wake-<name>` command for. Must share a LAN with this host";
      type = types.attrsOf (
        types.submodule (
          { name, ... }:
          {
            options = {
              mac = mkOption {
                type = types.str;
                description = "MAC address of the wired interface";
              };
              broadcast = mkOption {
                type = types.str;
                description = "Broadcast address of the shared LAN";
              };
              host = mkOption {
                type = types.str;
                default = name;
                description = "Name or address polled until T3 answers";
              };
            };
          }
        )
      );
    };
  };

  config = mkIf cfg.enable {
    users = {
      groups.${cfg.user} = { };
      users.${cfg.user} = {
        isNormalUser = true;
        group = cfg.user;
        inherit home;
        # claude-code: the wrapper only adds it to the server's PATH; signing in
        # needs it in a shell. tea: T3 reads Forgejo pull requests through it
        packages = [
          pkgs.claude-code
          pkgs.tea
        ];
      };
    };

    environment.systemPackages = [ package ] ++ mapAttrsToList mkWake cfg.wakeTargets;

    programs = {
      git.enable = true;
      direnv.enable = true;
      ssh = {
        knownHosts."forgejo.${domain}".publicKey = inputs.nix-secrets.forgejo.hostKey;
        extraConfig = ''
          Match localuser ${cfg.user} host forgejo.${domain}
            User forgejo
            IdentityFile ${sshKey}
            IdentitiesOnly yes
        '';
      };
    };

    # A pairing code is the only lock on the server, so keep it off the LAN
    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ cfg.port ];

    systemd.services.t3code = {
      description = "T3 Code server";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [
        "network-online.target"
        "tailscaled.service"
      ];

      environment = {
        HOME = home;
        SHELL = getExe pkgs.bashInteractive;
        # Agents need the same tools as a login shell
        PATH = mkForce "/etc/profiles/per-user/${cfg.user}/bin:/run/current-system/sw/bin";
        GIT_AUTHOR_NAME = inputs.nix-secrets.user.fullname;
        GIT_AUTHOR_EMAIL = inputs.nix-secrets.user.email;
        GIT_COMMITTER_NAME = inputs.nix-secrets.user.fullname;
        GIT_COMMITTER_EMAIL = inputs.nix-secrets.user.email;
      };

      # Generated here so the private key never leaves the host; the public half
      # has to be added to Forgejo once
      preStart = ''
        if [ ! -e ${sshKey} ]; then
          mkdir -p -m 700 ${home}/.ssh
          ${pkgs.openssh}/bin/ssh-keygen -q -t ed25519 -N "" -C "${cfg.user}@${config.networking.hostName}" -f ${sshKey}
        fi
      '';

      serviceConfig = {
        User = cfg.user;
        Group = cfg.user;
        WorkingDirectory = home;
        ExecStart = "${getExe' package "t3"} serve --host ${cfg.address} --port ${toString cfg.port}";
        Restart = "on-failure";
        RestartSec = 5;

        # An agent's runaway build should neither take the server down with it
        # nor starve the other services on this host
        OOMPolicy = "continue";
        MemoryHigh = "6G";
        MemoryMax = "8G";
        CPUWeight = 50;

        NoNewPrivileges = true;
        PrivateTmp = true;
      };
    };
  };
}
