# docs: <https://pi.dev/docs/latest>
# docs: `pi --help`
#
## nix operation
# - config: <repo:nix-community/home-manager:modules/programs/pi-coding-agent.nix>
# - extensions: <repo:nur-combined:repos/wenjinnn/pkgs/pi-packages>
#
## extensions
# - <https://pi.dev/packages>
# - see `nix operation` above for building/shipping in nix
#
## built-in tools
# from `pi --help`, built-in tools:
# - read   - Read file contents
# - bash   - Execute bash commands
# - edit   - Edit files with find/replace
# - write  - Write files (creates/overwrites)
# - grep   - Search file contents (read-only, off by default)
# - find   - Find files by glob pattern (read-only, off by default)
# - ls     - List directory contents (read-only, off by default)

{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.sane.programs.pi-coding-agent.config;
  deskoHostname = config.sane.hosts.by-name.desko.wg-home.ip;
  llamaCppModels = pkgs.llama-cpp-models.models;
  llamaCppModelList = builtins.attrValues llamaCppModels;
  offlineModels = pkgs.llama-cpp-models;
  llamaCppModelsJson = (pkgs.formats.json { }).generate "llama-cpp-models.json" {
    providers.llama-cpp = {
      baseUrl = "http://${deskoHostname}:11435";
      api = "openai-completions";
      apiKey = "none";
      models = lib.map (p: {
        inherit (p) id;
        name = p.id;
        # TODO: populate `contextWindow`, `reasoning`, `input`, `compat` fields
      }) llamaCppModelList;
    };
  };

  # pollinationsModelsJson = (pkgs.formats.json { }).generate "pollination-models.json" {
  #   providers.poll = {
  #     baseUrl = "https://text.pollinations.ai/v1";
  #     api = "openai-completions";
  #     apiKey = "none";
  #     models = [
  #       {
  #         id = "gpt-oss-20b";
  #         name = "gpt-oss-20b";
  #         cost.input = 0;
  #         cost.output = 0;
  #         cost.cacheRead = 0;
  #         cost.cacheWrite = 0;
  #         # guesses, from nanogpt's oss-20b
  #         contextWindow = 128000;
  #         maxTokens = 16384;
  #         reasoning = true;
  #         input = [
  #           "text"
  #         ];
  #       }
  #     ];
  #   };
  # };

  # config docs: <https://github.com/earendil-works/pi/tree/main/packages/coding-agent/docs/mcp.md>
  # schema is similar to pi-mcp-adapter's: <https://github.com/nicobailon/pi-mcp-adapter#config>
  # - but `exposure = "direct"` instead of `directTools = true`
  # - lives at ~/.config/pi/mcp.json instead of ~/.config/pi/mcp-adapter.json
  mcpConfig = (pkgs.formats.json { }).generate "mcp.json" {
    mcpServers = {
      # agent-lsp = {
      #   command = "agent-lsp";
      #   args = [
      #    "nix:nixd"
      #    "rust:rust-analyzer"
      #    "python:pyright-langserver,--stdio"
      #    "typescript:typescript-language-server,--stdio"
      #    "javascript:typescript-language-server,--stdio"
      #    "lua:lua-language-server"
      #   ];
      #   # directTools = true;
      # };
      ${if cfg.auto-zoekt then "auto-zoekt" else null} = {
        command = "auto-zoekt";
        args = [ "mcp" ];
        # directTools = true;
        exposure = "direct";
      };
      # ccc = {
      #   command = "ccc";
      #   args = [ "mcp" ];
      #   # just a single `search` tool.
      #   directTools = true;
      # };
      # ck = {
      #   command = "ck";
      #   args = [ "--serve" ];
      #   directTools = [
      #     "hybrid_search"
      #     "lexical_search"
      #     "semantic_search"
      #     "regex_search"
      #   ];
      # };
      ${if cfg.coderag then "coderag" else null} = {
        command = "coderag";
        args = [ "mcp" ];
        toolExposure = {
          search_code = "direct";
          search_files = "direct";
          # get_file = "codemode";
        };
      };
      # fetch = {
      #   # seemingly no command to fetch w/o applying any transformation
      #   command = "mcp-fetch-server";
      #   # directTools = true;
      #   directTools = [
      #     "fetch_html"
      #     "fetch_markdown"
      #     # "fetch_txt"
      #     # "fetch_json"  # parses the result as json and then stringifies it as json
      #     "fetch_readable"  # like Firefox's reader mode
      #     "fetch_youtube_transcript"
      #   ];
      # };
      # fetch = {
      #   command = "mcp-server-fetch";
      #   directTools = true;
      #   # lifecycle = "eager";
      # };
      fetch = {
        command = "sane-fetch";
        args = [ "mcp" ];
        exposure = "direct";
      };
      kiwix = {
        command = "kiwix-mcp";
        description = "Search/read local wikipedia and other archives";
        toolExposure = {
          search = "direct";
          inspect_article = "direct";
          read_article = "direct";
          list_archives = "deferred";
          list_references = "deferred";
          extract_image = "deferred";
        };
      };
      ${if cfg.ha-mcp then "home_assistant" else null} = {
        command = "ha-mcp";
        exposure = "deferred";
      };
      # XXX(2026-06-18): kagimcp requires emailing kagi support to be whitelisted
      # kagi = {
      #   command = "kagimcp";
      # };
      # markitdown = {
      #   # provides one "markitdown_convert_to_markdown" tool.
      #   # 67 tokens.. LLMs reach for it naturally, but takes 1-2 seconds to initialize.
      #   command = "markitdown-mcp";
      #   directTools = true;
      # };
      # mcpls = {
      #   command = "mcpls";
      #   directTools = true;
      # };
      playwright = {
        command = "playwright-mcp";
        args = lib.flatten [
          # from <repo:NixOS/nixpkgs:pkgs/by-name/pl/playwright-mcp/package.nix>
          [
            # `--browser {chrome,firefox,msedge,webkit}`
          ]
          [
            # `--caps [(devtools|pdf|vision),]*`
            "--caps"
            "devtools,pdf,vision"
          ]
          [
            # `--console-level {error,warning,info,debug}`
            "--console-level"
            "info"
          ]
          [
            "--headless"
          ]
          [
            # `--isolated`: don't persist browser state to disk
            "--isolated"
          ]
          [
            # `--mobile`: emulate a mobile device, so that servers reply with lighter-weight pages
            "--mobile"
          ]
          [
            # `--no-webmcp`: to not allow webpages to declare tools the harness may use
          ]
          [
            "--output-dir"
            "/tmp"
          ]
        ];
        toolExposure = {
          # models don't know to load the playwright MCP unless aggressively prompted;
          # after loading the MCP, they gravitate toward this sequence:
          # 1. browser_navigate  to some page
          # 2. browser_evaluate  to extract the desired content
          browser_navigate = "direct";
          browser_evaluate = "direct";
        };
      };
      search = {
        command = "kagi";
        args = [ "mcp" ];
        toolExposure = {
          # "kagi_ask_page"
          kagi_batch_search = "deferred";
          kagi_quick = "deferred"; # Get a Kagi Quick Answer
          kagi_search = "direct"; # Search Kagi
          kagi_translate = "deferred";
          # "kagi_news" # Fetch Kagi News stories for a category
          kagi_news_search = "deferred"; # Search the News tab of kagi.com
          # ----
          kagi_enrich_web = "hidden"; # "this command requires KAGI_API_TOKEN"
          kagi_extract = "hidden"; # Extract a page's full content as markdown (requires KAGI_API_KEY)
          kagi_fastgpt = "hidden"; # "this command requires KAGI_API_TOKEN"
          kagi_summarize = "hidden"; # Summarize a URL or text (requires KAGI_API_KEY)
        };
      };
      ${if cfg.semble then "semble" else null} = {
        command = "semble";
        # exposure = "direct";
        toolExposure = {
          search = "direct";
          find_related = "deferred";
        };
      };
      # serena = {
      #   # memory system, code search, but in practice not that helpful
      #   command = "serena";
      #   args = [ "start-mcp-server" ];
      # };
    };
  };
in
{
  sane.programs.pi-coding-agent = {
    configOption =
      with lib;
      mkOption {
        default = { };
        type = types.submodule {
          options = {
            auto-zoekt = mkOption {
              type = types.bool;
              default = false;
            };
            coderag = mkOption {
              type = types.bool;
              default = false;
            };
            ha-mcp = mkOption {
              type = types.bool;
              default = false;
            };
            pi-offline-provider = mkOption {
              type = types.bool;
              default = false;
            };
            semble = mkOption {
              type = types.bool;
              default = true;
            };
          };
        };
      };

    buildCost = 1;

    packageUnwrapped =
      let
        basePackage = pkgs.pi-coding-agent;
        # basePackage = pkgs.pi-coding-agent-latest;
        # basePackage = pkgs.pi-coding-agent.overrideAttrs (prevAttrs: {
        #   modelData = lib.warnIf (lib.versionOlder "1.5.2" prevAttrs.version)
        #     "nixpkgs pi-coding-agent is updated: remove overridden modelData?"
        #     pkgs.pi-coding-agent-latest.modelData;
        # });
      in
      basePackage.overrideAttrs (prevAttrs: {
        nativeBuildInputs = prevAttrs.nativeBuildInputs or [ ] ++ [
          pkgs.makeWrapper
        ];
        # upstream package wraps the program to add rg to PATH;
        # hijack that to also add the api key.
        #
        # env vars:
        # - LLAMA_BASE_URL: populating this is not required to use llama-cpp (i think);
        #                   only required to access its control plane, i.e. to manually load/unload models.
        # - PI_CODING_AGENT_DIR: Override config directory (default: ~/.pi/agent)
        # - PI_CODING_AGENT_SESSION_DIR: Override session storage directory (overridden by --session-dir)
        # - PI_PACKAGE_DIR: Override package directory
        # - PI_OFFLINE: Disable startup network operations (update checks, package update checks, telemetry)
        # - PI_SKIP_VERSION_CHECK: Skip the Pi version update check at startup
        # - PI_TELEMETRY: Override install/update telemetry (1/true/yes to enable, 0/false/no to disable)
        # - PI_CACHE_RETENTION: Set to long for extended prompt cache (Anthropic: 1h, OpenAI: 24h)
        #
        # placed in preInstall to support both nixpkgs' `pi-coding-agent` (which uses postFixup)
        # and earendil's package (uses installPhase)
        preInstall = ''
          extraMakeWrapperArgs=(
            --set-default PI_OFFLINE 1
            --set-default PI_SKIP_VERSION_CHECK 1
            --run 'export PI_CODING_AGENT_DIR=''${PI_CODING_AGENT_DIR:-$XDG_CONFIG_HOME/pi}'
            --run 'export LLAMA_BASE_URL=''${LLAMA_BASE_URL:-http://${deskoHostname}:11435}'
            --run '{ export NANOGPT_API_KEY=''${NANOGPT_API_KEY:-$(<"$XDG_CONFIG_HOME/nanogpt/nanogpt_api_key")}; } 2>/dev/null'
          )
          makeWrapper() {
            makeShellWrapper "$@" "''${extraMakeWrapperArgs[@]}"
          }
          wrapProgram() {
            wrapProgramShell "$@" "''${extraMakeWrapperArgs[@]}"
          }
          ${prevAttrs.preInstall or ""}
        '';
      });

    suggestedPrograms = [
      # "agent-lsp"
      # "ck"
      # "cocoindex-code"
      # "fetch-mcp"
      "kagi-cli"
      # "kagi-ken-cli"  # for pi-kagi
      # "kagimcp"
      "kiwix-mcp"
      # "markitdown-mcp"
      # "mcpls"
      # "mcp-server-fetch"
      "nanogpt-api"
      # "nanogpt-mcp"
      "nix-prefetch-git" # agents make use of this
      # "pandoc"  # for pi-markdown-preview
      # "pi-lens"
      "playwright-mcp"
      "sane-fetch"
      # "serena"
    ]
    ++ lib.optionals cfg.auto-zoekt [
      "auto-zoekt"
    ]
    ++ lib.optionals cfg.coderag [
      "coderag"
    ]
    ++ lib.optionals cfg.ha-mcp [
      "ha-mcp"
    ]
    ++ lib.optionals cfg.semble [
      "semble"
    ];

    sandbox.net = "clearnet";
    sandbox.whitelistPwd = true;
    sandbox.extraHomePaths = [
      # ".cache/ck"
      ".cache/coderag"
      ".cache/semble"
      ".cache/zoekt"
      # ".cocoindex_code"
      ".config/ha-mcp/ha-mcp.env"
      # ".config/kagi/kagi-api-key"
      # ".config/kagi/kagi_session_token"
      ".config/kagi-cli/config.toml"
      # ".config/mcpls"
      ".config/nanogpt/nanogpt_api_key"
      ".config/pi"
      ".local/share/kiwix-mcp"
      # ".pi-lens"
      # ".pi"  # default for if my `PI_CODING_AGENT_DIR` override doesn't take everywhere
      # for convenience
      "dev"
      "ref"
    ];
    sandbox.extraPaths = [
      "/nix/var/log/nix" # for `nix log ...`
      "/nix/var/nix/daemon-socket" # for `nix-build ...`
    ];

    # sandbox.whitelistWayland = true;  # for pi-md-export -> wl-copy
    # sandbox.keepPidsAndProc = true;  # likely required for wl-copy to work

    persist.byStore.private = [
      ".config/pi/sessions"
      ".config/pi/trust"
    ];
    fs.".config/pi/trust.json".symlink.target = "trust/trust.json";

    fs.".config/pi/mcp.json".symlink.target = mcpConfig;

    # edb-context-viewer: adds `/context` slash command
    # startup cost: 60ms
    fs.".config/pi/extensions/edb-context-viewer".symlink.target = pkgs.edb-context-viewer;

    # pi-btw: adds `/btw` slash command to ask an unrelated question (modal window)
    fs.".config/pi/extensions/pi-btw".symlink.target = pkgs.pi-btw;

    # startup cost: 480ms
    # fs.".pi/agent/claude-bridge.json".symlink.target = "../../.config/pi/claude-bridge.json";
    fs.".config/pi/extensions/pi-claude-bridge".symlink.target = pkgs.pi-claude-bridge;
    fs.".config/pi/claude-bridge.json".symlink.target =
      (pkgs.formats.json { }).generate "pi-claude-bridge.json"
        {
          askClaude = {
            enabled = false; # otherwise weaker models will just defer to Claude.
            allowFullMode = true;
            defaultIsolated = false;
            description = "Custom tool description override";
          };
          provider = {
            plan = "max";
            appendSystemPrompt = false; # XXX recommended so that we don't send Anthropic a "you are an agent in the Pi coding harness..." portion of the system prompt
            longContextExtraUsage = false;
            strictMcpConfig = true;
            # pathToClaudeCodeExecutable = lib.getExe pkgs.claude;
          };
        };

    # pi-claude-usage: adds `/usage` command
    # startup cost: 30ms
    fs.".config/pi/extensions/pi-claude-usage".symlink.target = pkgs.pi-claude-usage;

    # pi-codex-goal: startup cost: 180ms
    fs.".config/pi/extensions/pi-codex-goal".symlink.target = pkgs.pi-codex-goal;
    fs.".config/pi/prompts/create-goal.md".symlink.target =
      "${pkgs.pi-codex-goal}/prompts/create-goal.md";

    # fs.".config/pi/extensions/pi-context-view".symlink.target = pkgs.pi-context-view;

    # pi-offline-provider: provides `offline/*` models
    # startup cost: 480ms
    fs.${if cfg.pi-offline-provider then ".config/pi/extensions/offline-provider" else null} = {
      symlink.target = pkgs.pi-offline-provider;
    };
    fs.${if cfg.pi-offline-provider then ".config/pi/offline-provider/models" else null} = {
      symlink.target = offlineModels;
    };

    # pi-sane: adds `/reset`, `/prev` commands
    # startup cost: 20ms
    fs.".config/pi/extensions/pi-sane".symlink.target = pkgs.pi-sane;

    # pi-speeed: startup cost: 100ms
    fs.".config/pi/extensions/pi-speeed".symlink.target = pkgs.pi-speeed;
    fs.".config/pi/pi-speeed.json".symlink.target = (pkgs.formats.json { }).generate "pi-speeed.json" {
      footer = false; # save 1 line of chrome
      persistStats = false;
    };

    # pi-subagents: startup cost: 3440ms
    # it ships an extension, prompts, and a skill (pi-council: shim around the prompt).
    # - council.md
    # - gather-context-and-clarify.md
    # - parallel-cleanup.md
    # - parallel-research.md
    # - parallel-review.md
    # - review-loop.md
    # i intentionally don't link the prompts/skill: i expect i'm better off using my own.
    fs.".config/pi/extensions/pi-subagents".symlink.target = pkgs.pi-subagents;
    fs.".config/pi/extensions/subagent/config.json".symlink.target =
      (pkgs.formats.json { }).generate "pi-subagents-config.json"
        {
          # pi-subagents: don't declare the subagent tools until actually wanted.
          # they consume ~1.2k of context, which 95% of sessions don't use.
          # `toolActivation = "dynamic"` means to instead declare just one `subagents_enable` tool:
          # once called, the tools are enabled by prepending them into the system prompt (in effect).
          # for llama-cpp, this forces a full cache invalidation; for openai/anthropic, it somehow does not.
          # see: <https://github.com/nicobailon/pi-subagents/issues/2589>
          # XXX: toolActivation was dropped in pi-subagents 0.91.0 because fuck me.
          # toolActivation = "dynamic";
          # `pinToolDeclarations = true` (default) would write the tool decls to disk as part of the session,
          # so that outdated tools are declared when you resume a session after updating Pi. the fuck?
          pinToolDeclarations = false;
          # disabledFeatures = [ ... ];  # possible other way to trim tool decls
        };

    # pi-tool-repair fixes "Error: Upstream emitted malformed tool call data that could not be repaired"
    # startup cost: 120ms
    # fs.".config/pi/extensions/pi-tool-repair".symlink.target = pkgs.pi-tool-repair;

    # pi-vim: makes the input textarea behave like vim
    # startup cost: 300ms
    fs.".config/pi/extensions/pi-vim".symlink.target = pkgs.pi-vim;

    # pi-worktree: adds `/worktree` slash command to fork or merge git worktrees
    fs.".config/pi/extensions/pi-worktree".symlink.target = pkgs.pi-worktree;

    # fs.".config/pi/auth.json".symlink.target = let
    #   auth = pkgs.writers.writeJSON "pi-auth.json" {
    #     # this lets me manually load/unload models
    #     "llama.cpp" = {
    #       type = "api_key";
    #       env = {
    #         LLAMA_BASE_URL = "http://${deskoHostname}:11435";
    #       };
    #     };
    #   };
    #   # pi wants to create $(realpath ~/.config/pi/auth.json).lock on launch,
    #   # so force that to live on mutable storage even as auth.json lives in the store.
    #   # see: <https://github.com/earendil-works/pi/pull/11787#issuecomment-6846777190>
    #   authDir = pkgs.runCommand "config-pi-auth" { } ''
    #     mkdir $out
    #     cp ${auth} $out/auth.json
    #     ln -s /home/colin/.config/pi/auth.json.lock $out/auth.json.lock
    #   '';
    # in "${authDir}/auth.json";

    fs.".config/pi/models.json".symlink.target =
      pkgs.runCommand "pi-models.json"
        {
          nativeBuildInputs = [ pkgs.jq ];
          __structuredAttrs = true;
          models = [
            "${pkgs.nanogpt-data}/share/pi/models-nanogpt.json"
            "${llamaCppModelsJson}"
            ((pkgs.formats.json { }).generate "disabled.json" { }) # "${pollinationsModelsJson}"
          ];
        }
        ''
          jq --slurp '.[0] * .[1] * .[2]' \
            "''${models[@]}" \
            > $out
        '';
    fs.".config/pi/settings.json".symlink.target = (pkgs.formats.json { }).generate "pi-settings.json" {
      # defaultModel = "google/gemma-4-31b-it";
      # defaultProvider = "nano-gpt";
      # defaultModel = llamaCppModels.gemma-4-26b-a4b-it-qat-ud-q4_k_xl.id;
      # defaultModel = llamaCppModels.qwen3_5-122b-a10b-ud-q4_k_xl.id;
      # defaultModel = llamaCppModels.qwen3_5-122b-a10b-ud-iq4_xs.id;
      # defaultModel = llamaCppModels.qwen-agentworld-35b-a3b-ud-iq3_s.id;
      defaultModel = llamaCppModels.qwen3_6-35b-a3b-mtp-ud-q4_k_m.id;
      # defaultModel = llamaCppModels.spark-x2_6-4b-q4_k_m.id;  # about 2x faster than qwen3.6
      # defaultModel = llamaCppModels.nvidia-nemotron-3_5-bolt-e4b-ud-iq3_xxs.id; # less capable than Qwen-based models, but much faster
      defaultProvider = "llama-cpp";
      defaultThinkingLevel = "medium";
      editorPaddingX = 0;
      enableInstallTelemetry = false;
      fullscreenScrollbar = "always";
      # steeringMode dictates `[message]<enter>` behavior when the model is already busy.
      # - "all": when the turn ends, send *all* queued messages.
      # - "one-at-a-time": when the turn ends, send just one queued message, then repeat.
      # `<alt+enter>` is a similar feature, "follow-up messages" (defaults to one-at-a-time)
      steeringMode = "all";
      terminal.showTerminalProgress = true;
      theme = "system"; # v.s. "light";
      # default tuiMode is "fullscreen", which is actually not bad, except that:
      # - it has worse scrolling than native terminal scrolling (no fractional scrolling)
      # - scroll area is comparatively smaller, due to the large amount of chrome in the fixed input area (7-8 lines)
      # - doesn't inherit (i.e. blocks) native TUI scroll bindings (add Ctrl+PgUp/PgDown to keybindings.json to fix)
      # - breaks terminal-native URL handling (i.e. can't click-to-open links)
      # - breaks terminal-native selection copy
      tuiMode = "regular"; # v.s. "fullscreen"
      outputPad = 0;
      extensions = [
        # **disable** these extensions by default, as they either balloon startup time or token use.
        # enable them on a per-session basis with:
        # - `pi -e ~/.config/pi/extensions/pi-subagents`
        # - or a project-scope `.pi/settings.json` with `"extensions": ["~/.config/pi/extensions/pi-subagents"]`
        # "-extensions/pi-subagents/index.ts"
        # "-extensions/pi-claude-bridge/src/index.ts"
        # "-extensions/pi-claude-usage/src/index.ts"
        "!extensions/pi-subagents{,/**}"
        "!extensions/pi-claude-bridge{,/**}"
        "!extensions/pi-claude-usage{,/**}"
      ];
      # packages =
      #   let
      #     normalize =
      #       p:
      #       lib.pipe p [
      #         # convert the short form to a canonical attrset.
      #         (p: if lib.isDerivation p then { source = p; } else p)
      #         # give each entry a `name` to allow for easier external use.
      #         (p: p // { name = if builtins.isString p.source then p.source else p.source.pname; })
      #       ];
      #   in
      #   lib.map normalize (
      #     [
      #       # schema:
      #       # {
      #       #   "type": "object",
      #       #   "required": ["source"],
      #       #   "properties": {
      #       #     "source": {
      #       #       "type": "string"
      #       #     },
      #       #     "autoload": {
      #       #       "type": "boolean",
      #       #       "description": "When false, start empty and only apply explicit resource patterns."
      #       #     },
      #       #     "extensions": {
      #       #       "type": "array",
      #       #       "items": { "type": "string" }
      #       #     },
      #       #     "skills": {
      #       #       "type": "array",
      #       #       "items": { "type": "string" }
      #       #     },
      #       #     "prompts": {
      #       #       "type": "array",
      #       #       "items": { "type": "string" }
      #       #     },
      #       #     "themes": {
      #       #       "type": "array",
      #       #       "items": { "type": "string" }
      #       #     }
      #       #   }
      #       # }
      #       # wherever a field is omitted, it's defaulted from the extension's own manifest.
      #       # pi permits extra attributes beyond those declared.
      #       ### startup cost
      #       # measured via `hyperfine pi` with my usual config, and then again with the `autoload: false` for the measured extension.
      #       # with all extensions *disabled*, startup time is 480ms
      #       # measurements are *very* noisy.
      #       # {
      #       #   # adds `/context` slash command
      #       #   # startup cost: 60ms
      #       #   source = pkgs.edb-context-viewer;
      #       # }
      #       # {
      #       #   # startup cost: 480ms
      #       #   source = pkgs.pi-claude-bridge;
      #       #   autoload = false;
      #       # }
      #       # {
      #       #   # adds `/usage` command
      #       #   # startup cost: 30ms
      #       #   source = pkgs.pi-claude-usage;
      #       #   autoload = false;
      #       # }
      #       # {
      #       #   # startup cost: 180ms
      #       #   source = pkgs.pi-codex-goal;
      #       # }
      #       # {
      #       #   # adds `/reset`, `/prev` commands
      #       #   # startup cost: 20ms
      #       #   source = pkgs.pi-sane;
      #       # }
      #       # {
      #       #   # startup cost: 100ms
      #       #   source = pkgs.pi-speeed;
      #       # }
      #       # {
      #       #   # startup cost: 3440ms
      #       #   # source = pkgs.pi-subagents;
      #       #   source = "pi-subagents";
      #       #   # don't load the subagents extension by default;
      #       #   # users who want it can change this to `autoload = true` in their local .pi/settings.json file
      #       #   autoload = false;
      #       #   # extensions = [ "./index.ts" ];
      #       #   # pi-subagents provides the following prompts by default:
      #       #   # - council.md
      #       #   # - gather-context-and-clarify.md
      #       #   # - parallel-cleanup.md
      #       #   # - parallel-research.md
      #       #   # - parallel-review.md
      #       #   # - review-loop.md
      #       #   prompts = [ ];
      #       #   # pi-subagents provides the following skills by default:
      #       #   # - council-mode
      #       #   skills = [ ];
      #       # }
      #       # {
      #       #   # repairs "Error: Upstream emitted malformed tool call data that could not be repaired"
      #       #   # startup cost: 120ms
      #       #   source = pkgs.pi-tool-repair;
      #       # }
      #       # {
      #       #   # makes the input textarea behave like vim
      #       #   # startup cost: 300ms
      #       #   source = pkgs.pi-vim;
      #       # }
      #       # pkgs.edb-diff-files  # adds `/diff-files` slash command
      #       # pkgs.leohenon-pi-vim
      #       # pkgs.pi-btw  # adds `/btw` slash command for parallel side conversations
      #       # pkgs.pi-caveman  # adds `/caveman` slash command
      #       # pkgs.pi-cwd   # doesn't work when using the pi-claude-bridge provider
      #       # pkgs.pi-goal  # adds `/goal` slash command
      #       # pkgs.pi-kagi  # adds `web_search` tool
      #       # pkgs.pi-lens  # adds LSP support, but also a lot of tool noise
      #       # pkgs.pi-markdown-preview  # renders $LaTeX$, etc, but needs more deps (puppeteer?)
      #       # pkgs.pi-mcp-adapter  # adds MCP (Model Context Protocol) support
      #       # pkgs.pi-md-export  # adds `/md` slash command
      #       # pkgs.pi-move-session  # adds `/move-session` slash command
      #       # pkgs.pi-simplify  # adds `/simplify` slash command
      #       # pkgs.pi-worktree  # adds `/worktree` slash command
      #     ]
      #     # ++ lib.optionals cfg.pi-offline-provider [
      #     #   {
      #     #     # provides `offline/*` models
      #     #     # startup cost: 480ms
      #     #     source = pkgs.pi-offline-provider;
      #     #     # XXX(2026-12-27): there is no clean toggle for pi-offline-provider;
      #     #     # set `autoload = false` and Pi will then warn about unknown `offline/*` models at launch.
      #     #     # remove the `offline/*` models from `enabledModels`, and pi-offline-provider is unusable even
      #     #     # when manually loaded.
      #     #     # TODO: actually optimize the start time; don't launch llama-server from the blocking init function, e.g.
      #     #     # autoload = false;
      #     #   }
      #     # ]
      #   );
      enabledModels =
        lib.mapAttrsToList (_: m: "llama-cpp/${m.id}") llamaCppModels
        ++ (lib.optionals cfg.pi-offline-provider (
          lib.mapAttrsToList (_: m: "offline/${m.id}") offlineModels.models
        ))
        ++ [
          # default set for Ctrl+P cycling
          # # "llama-cpp/${llamaCppModels.gemma-4-12b-it-qat-ud-q4_k_xl.id}"
          # # "llama-cpp/${llamaCppModels.gemma-4-e4b-it-qat-ud-q4_k_xl.id}"
          # "llama-cpp/${llamaCppModels.gemma-4-26b-a4b-it-qat-ud-q4_k_xl.id}"
          # "llama-cpp/${llamaCppModels.gemma-4-31b-it-qat-ud-q4_k_xl.id}"
          # "llama-cpp/${llamaCppModels.qwen-agentworld-35b-a3b-ud-iq2_m.id}"
          # "llama-cpp/${llamaCppModels.qwen-agentworld-35b-a3b-ud-iq3_s.id}"
          # "llama-cpp/${llamaCppModels.qwen-agentworld-35b-a3b-iq4_nl.id}"
          # "llama-cpp/${llamaCppModels.qwen3_6-35b-a3b-mtp-ud-q4_k_m.id}"
          # "llama-cpp/${llamaCppModels.qwen3_6-27b-mtp-q4_k_m.id}"
          # "llama-cpp/${llamaCppModels.qwen3_5-9b-q4_k_m.id}"
          # "llama-cpp/${llamaCppModels.qwen3_5-122b-a10b-ud-iq4_xs.id}"
          # # "llama-cpp/${llamaCppModels.qwen3_5-122b-a10b-ud-q4_k_xl.id}"
          # "llama-cpp/${llamaCppModels.step3_7-flash-iq4_xs.id}"
          # "poll/gpt-oss-20b"
          # "qwen3.5-122b-a10b"
          # "google/gemma-4-31b-it"
          # "moonshotai/kimi-k2.6"
          # "moonshotai/kimi-k3"  # N.B.: k3 is worse than terra in most measures (cost, capability, speed)
          "openai/gpt-6-luna" # $0.50/1M output <https://nano-gpt.com/models/text/openai/gpt-6-luna>
          "openai/gpt-6.2-sol" # $10/1M output <https://nano-gpt.com/models/text/openai/gpt-6.2-sol>
          # "anthropic/claude-sonnet-5.6" # $10/1M output <https://nano-gpt.com/models/text/anthropic/claude-sonnet-5.6>
          "anthropic/claude-opus-5.6" # $20/1M output <https://nano-gpt.com/models/text/anthropic/claude-opus-5.6>
          "deepseek/deepseek-v4-flash-latest" # $0.60/1M output <https://nano-gpt.com/models/text/deepseek/deepseek-v4-flash-latest>
          "qwen/qwen3.8-flash" # $0.47/1M output <https://nano-gpt.com/models/text/qwen/qwen3.8-flash>
          "z-ai/glm-5.3-flash" # $0.30/1M output <https://nano-gpt.com/models/text/z-ai/glm-5.3-flash>
          # "deepseek/deepseek-latest"
          # "zai-org/glm-latest"
          # "x-ai/grok-latest"
          # "openai/gpt-chat-latest"
          # "google/gemini-pro-latest"
          # "anthropic/claude-opus-latest"
          # "mercury-2"
          # "google/gemini-flash-latest"
          # "moonshotai/kimi-latest"
          # "openai/gpt-oss-120b"
          # "auto-model-basic"
        ];
      treeFilterMode = "user-only";
      branchSummary.skipPrompt = true;
    };

    # SYSTEM.md or APPEND_SYSTEM.md for prompt customization.
    # see: packages/coding-agent/src/core/system-prompt.ts
    #
    # populating SYSTEM.md causes this prompt:
    # ```md
    # {SYSTEM.md}
    #
    # {APPEND_SYSTEM.md}
    #
    # # Project Context
    #
    # Project-specific instructions and guidelines:
    #
    # %{foreach(filePath,content)}
    # ## {filePath}
    #
    # {content}
    # %{endforeach}
    #
    # The following skills provide specialized instructions for specific tasks.
    # Use the read tool to load a skill's file when the task matches its description.
    # When a skill file references a relative path, resolve it against the skill directory (parent of SKILL.md / dirname of the path) and use that absolute path in tool commands.
    #
    # <available_skills>
    #   <skill>
    #     <name>{skill.name}</name>
    #     <description>{skill.description}</description>
    #     <location>{skill.location}</location>
    #   </skill>
    # </available_skills>
    #
    # Current date: {date}
    # Current working directory: {promptCwd}
    # ```
    #
    # Otherwise, the default prompt is something like:
    # ```
    # You are an expert coding assistant operating inside pi, a coding agent harness. You help users by reading files, executing commands, editing code, and writing new files.
    #
    # Available tools:
    # {toolsList}
    #
    # In addition to the tools above, you may have access to other custom tools depending on the project.
    #
    # Guidelines:
    # {guidelines}
    #
    # Pi documentation (read only when the user asks about pi itself, its SDK, extensions, themes, skills, or TUI):
    # - Main documentation: {readmePath}
    # - Additional docs: {docsPath}
    # - Examples: {examplesPath} (extensions, custom tools, SDK)
    # - When asked about: extensions (docs/extensions.md, examples/extensions/), themes (docs/themes.md), skills (docs/skills.md), prompt templates (docs/prompt-templates.md), TUI components (docs/tui.md), keybindings (docs/keybindings.md), SDK integrations (docs/sdk.md), custom providers (docs/custom-provider.md), adding models (docs/models.md), pi packages (docs/packages.md)
    # - When working on pi topics, read the docs and examples, and follow .md cross-references before implementing
    # - Always read pi .md files completely and follow links to related docs (e.g., tui.md for TUI API details)`;
    #
    # {appendSection}
    #
    # {skills}
    # {date and cwd}
    # ```
    #
    # default `{toolsList}`:
    # ```
    # - read: Read file contents
    # - bash: Execute bash commands
    # - edit: Make surgical edits
    # - write: Create or overwrite files
    # ```
    #
    # default `{guidelines}`:
    # ```
    # - Use bash for file operations like ls, rg, find
    # - Be concise in your responses
    # - Show file paths clearly when working with files
    # ```
    # if grep/find/ls tools are enabled, then the first guideline is instead `Prefer grep/find/ls tools over bash for file exploration (faster, respects .gitignore)`
    fs.".config/pi/SYSTEM.md".symlink.text = ''
      You are an expert coding assistant operating inside an agent harness on a NixOS system. You help users by reading files, executing commands, editing code, and writing new files.

      Guidelines:
      - If invoked from a git worktree, do all edits inside that tree -- do not edit adjacent or parent checkouts
      - Prefer minimal changes
      - Before making a change, search the codebase for similar files to reference, and follow existing conventions
      - When working with 3rd-party repositories check a project's pull requests and issue tracker before making code-level changes
      - Always verify your work by building relevant targets, invoking tests, or executing the actual code in a non-destructive manner (e.g. dry-run)
      - Be concise in your responses and comments
      - Render complete file paths when discussing them: src/main.c -- not just main.c -- if the file lives at $PWD/src/main.c
      - Do NOT modify system or user config files without explicit consent (no `git config set`, etc)
      - Do NOT remove files from the nix store without explicit consent (no `nix-collect-garbage`, `nix-store --delete`, etc)
      - Specify explicit timeouts for any recursive filesystem operations (`grep -r`, `find`, etc)

      Things to know about this environment:
      - ~/ref/repos contains several hundred git checkouts organized by $owner/$repo: consult these first when looking for third-party sources. When cloning public repos, place them in this directory rather than a temporary directory, and follow existing name conventions. Always perform full clones -- disk space is cheap.
      - Although a nix-based environment, `NIX_PATH` might not be set. This is intentional: invoke nix commands (`nix-build`, `nix-env`, etc) exactly as the user has specified.
    '';

    # for consideration:
    # - This is a git-focused environment. Projects or instructions may reference mercurial: fall back to `git` (cinnabar) operations at the earliest sign that `hg` is inoperational.
    # - If the necessary tool for the job isn't listed above, use `echo $PATH | xargs -d ':' ls` to check for a suitable alternative
    # - Use `nix-build ~/dev/3rd/nixpkgs -A PACKAGE` to access binaries for any other package
    # - Also consider `nix-build ~/dev/3rd/nixpkgs -A PACKAGE.src` to access sources
    # - Show file paths clearly when working with files
    # - N.B.: Future instructions may make reference to hg (mercurial), but the remote may be hg even as the checkout is git (via e.g. git-cinnabar): use whichever frontend matches the local checkout.
    # - Use `nanogpt-api search` (from bash) for web searches
    # - Prefer rg over grep as it honors files such as .gitignore
    # - Use `kagi-ken-cli search` (from bash) for web searches
    # - `kagi-ken-cli "my search phrase"` -> search the web (json response)
    # - Use bash for operations like ls, rg, find, curl
    # - You drive requested tasks to completion without stopping for guidance except when truly stuck.
    # - ~/ref/repos and /nix/store contain MILLIONS of files: do NOT perform `grep -r` operations over these directories; explicitly limit the duration of any `find` operations.
    #
    # Available tools:
    # - read: Read file contents
    # - bash: Execute bash commands
    # - edit: Make surgical edits
    # - write: Create or overwrite files

    # Programs available through bash:
    # - `curl`
    # - `rg` -> use instead of grep; it honors .gitignore
    # - everything else you'd expect in a typical dev environment
  };

  sane.programs.fontconfig.config = lib.mkIf config.sane.programs.pi-coding-agent.enabled {
    extraPackages = [
      # pi-speeed needs a custom font for its bunny animation
      pkgs.pi-speeed.assets
    ];
  };
}
