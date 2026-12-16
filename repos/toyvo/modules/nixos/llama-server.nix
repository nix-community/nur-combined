# NixOS service module for llama.cpp's llama-server in router mode.
# Serves a directory of GGUF models over HTTP/OpenAI-compatible API for
# LAN clients (e.g. pi via its native llama.cpp provider: /llama + /model).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.llama-server;
in
{
  options.services.llama-server = {
    enable = lib.mkEnableOption "llama-server LLM router (multi-model GGUF serving)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.llama-cpp-vulkan;
      example = lib.literalExpression "pkgs.llama-cpp-rocm";
      description = ''
        llama.cpp build providing `llama-server`. Default is the Vulkan
        build (broadest AMD iGPU support, e.g. Strix Halo gfx1151).
        Swap to `pkgs.llama-cpp-rocm` for the fastest path if ROCm
        detects the GPU (may need HSA_OVERRIDE_GFX_VERSION).
      '';
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "0.0.0.0";
      description = "Address the router listens on. LAN serving needs 0.0.0.0.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 9931;
      description = "Port the router listens on (pi llama.cpp default).";
    };

    modelsDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/llama-models";
      description = "Directory of GGUF files (or per-model subdirectories) served by the router.";
    };

    gpuLayers = lib.mkOption {
      type = lib.types.either lib.types.ints.positive (lib.types.enum [ "all" ]);
      default = "all";
      example = 32;
      description = "Layers to offload to the GPU (-ngl). Use a number for partial offload when full offload exceeds device memory.";
    };

    contextSize = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = 200000;
      description = ''
        Router-wide context size in tokens (-c). Lower if the box OOMs.
        A command-line `-c` beats any `ctx-size` in a models preset, so set
        this to null when per-model presets should own the context size.
      '';
    };

    modelsPreset = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        INI file passed as --models-preset: per-model overrides (context,
        KV cache types, speculative decoding, sampling) keyed by model name
        (the GGUF file or per-model subdirectory name in modelsDir).
      '';
    };

    openFirewall = lib.mkEnableOption "opening the firewall for the llama-server port";

    environment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        HSA_OVERRIDE_GFX_VERSION = "11.5.1";
      };
      description = "Extra environment variables for the router (e.g. ROCm overrides).";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "--jinja"
        "--api-key"
        "secret"
      ];
      description = "Extra flags appended to the llama-server command line.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.llama = {
      isSystemUser = true;
      group = "llama";
      description = "llama-server service user";
    };
    users.groups.llama = { };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

    systemd.services.llama-server = {
      description = "llama-server LLM router";
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];

      # Router mode: NO --model/-m/-hf flags (those switch to single-model
      # mode and pi's /llama management sees nothing). Models are
      # discovered from --models-dir and loaded on demand.
      environment = cfg.environment;

      serviceConfig = {
        Type = "simple";
        User = "llama";
        Group = "llama";
        SupplementaryGroups = [
          "render"
          "video"
        ];
        WorkingDirectory = cfg.modelsDir;
        StateDirectory = "llama-models";
        StateDirectoryMode = "0750";
        ExecStart = lib.escapeShellArgs (
          [
            "${cfg.package}/bin/llama-server"
            "--host"
            cfg.host
            "--port"
            (toString cfg.port)
            "--models-dir"
            cfg.modelsDir
            "--no-models-autoload"
            "-ngl"
            (toString cfg.gpuLayers)
          ]
          ++ lib.optionals (cfg.contextSize != null) [
            "-c"
            (toString cfg.contextSize)
          ]
          ++ lib.optionals (cfg.modelsPreset != null) [
            "--models-preset"
            (toString cfg.modelsPreset)
          ]
          ++ cfg.extraArgs
        );
        Restart = "on-failure";
        RestartSec = "3s";
      };
    };
  };
}
