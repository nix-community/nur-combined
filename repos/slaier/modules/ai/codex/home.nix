{ config, pkgs, ... }:
{
  home.packages = with pkgs; [
    bubblewrap
    ccusage
    herdr
    nur.repos.natsukium.playwright-cli
    rtk
  ];
  sops.secrets.github_mcp_pat = { };
  sops.templates."codex.env" = {
    content = ''
      GITHUB_PAT_TOKEN=${config.sops.placeholder.github_mcp_pat}
    '';
    path = "${config.xdg.configHome}/codex/.env";
  };
  systemd.user.tmpfiles.rules = [
    "d /tmp/codex-runtime-${config.home.username} 0700 - - -"
  ];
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
      SessionStart = [
        {
          hooks = [
            {
              type = "command";
              command = "bash ${pkgs.herdr}/share/herdr/integrations/codex/herdr-agent-state.sh session";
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
      model_reasoning_effort = "max";
      plan_mode_reasoning_effort = "max";
      show_raw_agent_reasoning = true;
      model_provider = "litellm";
      forced_login_method = "api";
      model_providers.litellm = {
        name = "Lite LLM";
        base_url = "http://localhost:4000/v1";
        model_catalog_url = "http://localhost:4000/v1/models";
        wire_api = "responses";
        stream_idle_timeout_ms = 7200000;
        stream_max_retries = 5;
        request_max_retries = 4;
      };
      mcp_servers = {
        github = {
          url = "https://api.githubcopilot.com/mcp/";
          bearer_token_env_var = "GITHUB_PAT_TOKEN";
          enabled_tools = [
            "get_commit"
            "get_file_contents"
            "get_latest_release"
            "get_release_by_tag"
            "get_tag"
            "issue_read"
            "list_branches"
            "list_commits"
            "list_issues"
            "list_pull_requests"
            "list_releases"
            "list_tags"
            "pull_request_read"
            "search_code"
            "search_commits"
            "search_issues"
            "search_pull_requests"
            "search_repositories"
            "search_users"
          ];
        };
      };
      default_permissions = "project-edit";
      features = {
        api_key_model_discovery = true;
        hooks = true;
        network_proxy = true;
      };
      permissions.project-edit = {
        extends = ":workspace";
        filesystem = {
          "${config.xdg.cacheHome}/nix" = "write";
          "${config.xdg.cacheHome}/treefmt" = "write";
        };
        network = {
          enabled = true;
          allow_upstream_proxy = true;
          domains."*" = "allow";
          dangerously_allow_all_unix_sockets = true;
        };
      };
      shell_environment_policy.set = {
        XDG_RUNTIME_DIR = "/tmp/codex-runtime-${config.home.username}";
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
