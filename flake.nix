{
  description = "Daniel's Nix/NixOS Config";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nur.url = "github:nix-community/NUR";

    snowfall-lib = {
      url = "github:snowfallorg/lib";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware.url = "github:nixos/nixos-hardware/master";

    sops-nix = {
      url = "github:mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-secrets = {
      url = "git+ssh://git@github.com/danielpieper/nix-secrets.git?ref=main&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence.url = "github:nix-community/impermanence";
    lanzaboote.url = "github:nix-community/lanzaboote";

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin.url = "github:catppuccin/nix";
    nix-index-database.url = "github:nix-community/nix-index-database";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-anywhere = {
      url = "github:numtide/nixos-anywhere";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        disko.follows = "disko";
      };
    };

    nixos-generators = {
      url = "github:nix-community/nixos-generators";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    comma = {
      url = "github:nix-community/comma";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    firefox-gnome-theme = {
      url = "github:rafaelmardojai/firefox-gnome-theme";
      flake = false;
    };

    zjstatus.url = "github:dj95/zjstatus";

    catppuccin-obs = {
      url = "github:catppuccin/obs";
      flake = false;
    };

    grafana-dashboards = {
      url = "github:rfmoz/grafana-dashboards";
      flake = false;
    };
    restic-exporter = {
      url = "github:ngosang/restic-exporter";
      flake = false;
    };

    teslamate = {
      url = "github:teslamate-org/teslamate";
      # No nixpkgs.follows: teslamate builds with beam.packagesWith, which
      # nixpkgs removed, so it needs the nixpkgs it pins itself.
      # Retry the follows once upstream moves to an OTP-specific set.
    };

    lazyvim = {
      url = "git+ssh://forgejo@forgejo.naseschief.de/daniel/nvim.git";
      flake = false;
    };

    ventx = {
      url = "git+ssh://git@git.ventx.org/daniel/nix.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pre-commit-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-dns = {
      url = "github:Janik-Haag/nixos-dns";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    projectz = {
      url = "git+ssh://forgejo@forgejo.naseschief.de/daniel/projectz.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    evitts = {
      url = "git+ssh://forgejo@forgejo.naseschief.de/daniel/evitts.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    btkm = {
      url = "git+ssh://forgejo@forgejo.naseschief.de/daniel/btkm.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    tuxedo-nixos.url = "github:sund3RRR/tuxedo-nixos";

    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agent-sandbox = {
      url = "github:archie-judd/agent-sandbox.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    let
      lib = inputs.snowfall-lib.mkLib {
        inherit inputs;
        src = ./.;

        snowfall = {
          metadata = "flocke";
          namespace = "flocke";
          meta = {
            name = "flocke";
            title = "Daniel's Nix Flake";
          };
        };
      };
      dnsConfig = {
        inherit (inputs.self) nixosConfigurations;
        extraConfig = import "${inputs.nix-secrets}/dns";
      };
    in
    lib.mkFlake {
      # nixpkgs 26.11 dropped x86_64-darwin, which broke evaluating it
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      channels-config = {
        allowUnfree = true;
      };

      systems.modules.nixos = with inputs; [
        stylix.nixosModules.stylix
        home-manager.nixosModules.home-manager
        disko.nixosModules.disko
        lanzaboote.nixosModules.lanzaboote
        impermanence.nixosModules.impermanence
        sops-nix.nixosModules.sops
        teslamate.nixosModules.default
        nixos-dns.nixosModules.dns
        tuxedo-nixos.nixosModules.default
        niri.nixosModules.niri
      ];

      systems.hosts = {
        tars.modules = with inputs; [
          nixos-hardware.nixosModules.tuxedo-infinitybook-pro15-gen10-amd
          nixos-hardware.nixosModules.common-gpu-amd
        ];
      };

      # homes.modules = with inputs; [
      #   impermanence.nixosModules.home-manager.impermanence
      # ];

      overlays = with inputs; [
        nur.overlays.default
        llm-agents.overlays.shared-nixpkgs
      ];

      deploy = lib.mkDeploy { inherit (inputs) self; };

      # DNS outputs live outside `packages/` on purpose: they depend on
      # `self.nixosConfigurations`, and Snowfall's package overlay evaluates
      # every discovered package's `meta` strictly. Since nixpkgs' `linkFarm`
      # derives `meta.position` from its entries, discovering them here would
      # make any `pkgs.flocke.*` reference inside a host config recurse back
      # into `nixosConfigurations`.
      outputs-builder = channels: {
        # Only the schema check: deploy-activate builds every host's system.
        # deploy-schema would too, as the profile paths carry string context,
        # so drop that and validate the plain structure.
        # Not in checks/: Snowfall's checks discovery expects one derivation
        # per directory.
        checks =
          let
            withoutContext = lib.mapAttrsRecursiveCond (v: !(lib.isDerivation v)) (
              name: v: if lib.last name == "path" then builtins.unsafeDiscardStringContext "${v}" else v
            ) inputs.self.deploy;
          in
          {
            inherit
              (inputs.deploy-rs.lib.${channels.nixpkgs.stdenv.hostPlatform.system}.deployChecks withoutContext)
              deploy-schema
              ;
          };
        packages = {
          # nix build .#octodns
          octodns = import ./dns/octodns.nix {
            inherit inputs;
            pkgs = channels.nixpkgs;
          };
          # nix build .#zonefiles
          zonefiles = import ./dns/zonefiles.nix {
            inherit inputs;
            pkgs = channels.nixpkgs;
          };
        };
      };

      # nix eval .#dnsDebugHost
      dnsDebugHost = inputs.nixos-dns.utils.debug.host inputs.self.nixosConfigurations.hal;

      # nix eval .#dnsDebugConfig
      dnsDebugConfig = inputs.nixos-dns.utils.debug.config dnsConfig;
    };
}
