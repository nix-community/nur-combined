{ config, pkgs, ... }:
{
  home.packages = with pkgs; [
    bubblewrap
    nur.repos.natsukium.playwright-cli
    rtk
  ];
  sops.secrets.spark_api_key = { };
  sops.templates."codex.env" = {
    content = ''
      SPARK_API_KEY=${config.sops.placeholder.spark_api_key}
    '';
    path = "${config.xdg.configHome}/codex/.env";
  };
  programs.codex = {
    enable = true;
    hooks = {
      PreToolUse = [
        {
          matcher = "Bash";
          hooks = [
            {
              type = "command";
              command = "rtk hook codex";
            }
          ];
        }
      ];
    };
    skills = {
      grilling = pkgs.agent-skills.github.mattpocock.skills.grilling;
      playwright-cli = pkgs.agent-skills.github.microsoft.playwright-cli.playwright-cli;
      ponytail = pkgs.agent-skills.github.dietrichgebert.ponytail.ponytail;
      ponytail-review = pkgs.agent-skills.github.dietrichgebert.ponytail.ponytail-review;
    };
    settings = {
      model = "spark-x2.6";
      model_provider = "spark";
      forced_login_method = "api";
      model_reasoning_effort = "high";
      model_providers.spark = {
        name = "Spark X2.5";
        base_url = "https://maas-api.cn-huabei-1.xf-yun.com/v1";
        wire_api = "responses";
        env_key = "SPARK_API_KEY";
        env_key_instructions = "Set APIKEY to the iFlytek platform API key";
      };
      default_permissions = "project-edit";
      features.network_proxy = true;
      permissions.project-edit = {
        extends = ":workspace";
        filesystem = {
          "${config.xdg.cacheHome}/nix" = "write";
        };
        network = {
          enabled = true;
          allow_upstream_proxy = true;
          domains."*" = "allow";
        };
      };
      tui = {
        screen_reader_detection_done = true;
        status_line = [
          "model-with-reasoning"
          "current-dir"
          "thread-name"
          "context-used"
          "used-tokens"
        ];
        status_line_use_colors = true;
      };
      check_for_update_on_startup = false;
    };
    mutableSettings = true;
  };
}
