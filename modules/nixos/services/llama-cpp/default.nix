{
  config,
  lib,
  pkgs,
  ...
}:
with lib;
let
  cfg = config.services.flocke.llama-cpp;
in
{
  options.services.flocke.llama-cpp = {
    enable = mkEnableOption "Enable llama.cpp inference server";

    acceleration = mkOption {
      type = types.enum [
        "cpu"
        "rocm"
        "vulkan"
      ];
      default = "cpu";
      description = "Hardware acceleration backend to use";
    };

    port = mkOption {
      type = types.port;
      default = 11434;
      description = "Port for the llama-server API";
    };

    hfRepo = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL";
      description = ''
        HuggingFace `<user>/<repo>[:quant]` to serve. llama-server downloads it
        (all shards of a split GGUF) into /var/cache/llama-cpp on first start.
      '';
    };

    model = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "Path to a local GGUF model file, instead of hfRepo";
    };

    alias = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Model id the OpenAI-compatible API reports and accepts";
    };

    contextSize = mkOption {
      type = types.int;
      default = 32768;
      description = "Context window size";
    };

    settings = mkOption {
      type = types.attrs;
      default = { };
      description = "Extra llama-server arguments, merged into services.llama-cpp.settings";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = (cfg.hfRepo == null) != (cfg.model == null);
        message = "services.flocke.llama-cpp: set exactly one of hfRepo or model";
      }
    ];

    services.llama-cpp = {
      enable = true;
      package = pkgs.llama-cpp.override {
        vulkanSupport = cfg.acceleration == "vulkan";
        rocmSupport = cfg.acceleration == "rocm";
      };
      settings = {
        inherit (cfg) port;
        jinja = true;
        n-gpu-layers = 99;
        ctx-size = cfg.contextSize;
      }
      // optionalAttrs (cfg.hfRepo != null) { hf-repo = cfg.hfRepo; }
      // optionalAttrs (cfg.model != null) { inherit (cfg) model; }
      // optionalAttrs (cfg.alias != null) { inherit (cfg) alias; }
      // cfg.settings;
    };

    environment.systemPackages = [ config.services.llama-cpp.package ];
  };
}
