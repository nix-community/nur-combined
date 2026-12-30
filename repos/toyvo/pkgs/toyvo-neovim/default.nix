{
  pkgs,
  lib,
  inputs ? (import ../../.tack) { },
  nil,
  nixfmt,
  # Runtime tools for LSP and telescope
  git,
  ripgrep,
  fd,
  lua-language-server,
  rust-analyzer,
  typescript-language-server,
  bash-language-server,
  yaml-language-server,
  tree-sitter,
  marksman,
  vscode-langservers-extracted,
  pyright,
  gopls,
}:

let
  ourLib = import ../../lib { inherit inputs lib; };
  nightly = builtins.fromJSON (builtins.readFile ./versions.json);
  # Track nightly neovim: override just neovim-unwrapped in the package
  # set handed to nvf. Bumped by ./update.ts (registered in
  # scripts/update-all.ts); drop the override to return to nixpkgs neovim.
  # Neovim nightly >= 2026-12-11 links libghostty-vt unconditionally
  # (find_package(Ghostty REQUIRED)); pinned nixpkgs predates it, so vendor
  # the exact release neovim's cmake.deps/deps.txt pins (see ../libghostty-vt).
  libghostty-vt = pkgs.callPackage ../libghostty-vt { };
  nightlyPkgs = pkgs.extend (
    final: prev: {
      neovim-unwrapped = prev.neovim-unwrapped.overrideAttrs (old: {
        version = nightly.version;
        src = prev.fetchFromGitHub {
          owner = "neovim";
          repo = "neovim";
          rev = nightly.rev;
          hash = nightly.hash;
        };
        buildInputs = (old.buildInputs or [ ]) ++ [ libghostty-vt ];
        # Nightly moves daily and its own test suite is occasionally red
        # (e.g. treesitter specs on the pinned commit); upstream CI gates
        # the release, so don't gate the packaging on it.
        doCheck = false;
        # Our version label (nightly-<date>-g<sha>) never appears in
        # `nvim --version`, which prints upstream's own v0.13.0-dev tag.
        doInstallCheck = false;
      });
    }
  );
  # `inputs.nvf` is the *evaluated* nvf flake: forcing it needs an
  # eval-time fetch of the pin, which NUR's restricted evaluation forbids
  # whenever the pin isn't in the evaluator's store (issue #672). NUR gets
  # an empty input set (see default.nix), so `or` selects the `throw`
  # without forcing anything -- and `throw` is the one error class
  # `tryEval` catches, so the package is omitted instead of failing eval.
  nvfLib = (inputs.nvf or (throw "toyvo-neovim requires the nvf flake input")).lib;
  nvfConfig = nvfLib.neovimConfiguration {
    pkgs = nightlyPkgs;
    modules = [
      {
        config.vim = {
          viAlias = true;
          vimAlias = true;

          luaConfigPre = ''
            vim.g.mapleader = " "
            vim.g.maplocalleader = " "
          '';

          lineNumberMode = "relNumber";
          undoFile.enable = true;
          searchCase = "smart";

          options = {
            tabstop = 2;
            softtabstop = 2;
            shiftwidth = 2;
            expandtab = true;
            cursorline = true;
            mouse = "a";
            scrolloff = 10;
            signcolumn = "yes";
            splitbelow = true;
            splitright = true;
            confirm = true;
            updatetime = 250;
            timeoutlen = 300;
          };

          luaConfigPost = ''
            vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }
            vim.opt.list = true

            vim.api.nvim_create_autocmd('TextYankPost', {
              desc = 'Highlight when yanking text',
              group = vim.api.nvim_create_augroup('highlight-yank', { clear = true }),
              callback = function()
                vim.hl.hl_op()
              end,
            })
          '';

          keymaps = [
            {
              key = "<Esc>";
              mode = "n";
              action = ''<Cmd>nohlsearch<Bar>call nvim_buf_clear_namespace(0, nvim_create_namespace("nvim.multicursor"), 0, -1)<CR>'';
              desc = "Clear search highlights and multicursors";
            }
            {
              key = "<C-h>";
              mode = "n";
              action = "<C-w><C-h>";
              desc = "Move focus to left window";
            }
            {
              key = "<C-j>";
              mode = "n";
              action = "<C-w><C-j>";
              desc = "Move focus to lower window";
            }
            {
              key = "<C-k>";
              mode = "n";
              action = "<C-w><C-k>";
              desc = "Move focus to upper window";
            }
            {
              key = "<C-l>";
              mode = "n";
              action = "<C-w><C-l>";
              desc = "Move focus to right window";
            }
            {
              key = "<leader>q";
              mode = "n";
              action = "<cmd>lua vim.diagnostic.setloclist()<CR>";
              desc = "Open diagnostic [Q]uickfix list";
            }
            {
              key = "[d";
              mode = "n";
              action = "<cmd>lua vim.diagnostic.goto_prev()<CR>";
              desc = "Previous [D]iagnostic";
            }
            {
              key = "]d";
              mode = "n";
              action = "<cmd>lua vim.diagnostic.goto_next()<CR>";
              desc = "Next [D]iagnostic";
            }
            {
              key = "<leader>sh";
              mode = "n";
              action = "<cmd>Telescope help_tags<CR>";
              desc = "[S]earch [H]elp";
            }
            {
              key = "<leader>sk";
              mode = "n";
              action = "<cmd>Telescope keymaps<CR>";
              desc = "[S]earch [K]eymaps";
            }
            {
              key = "<leader>sf";
              mode = "n";
              action = "<cmd>Telescope find_files<CR>";
              desc = "[S]earch [F]iles";
            }
            {
              key = "<leader>ss";
              mode = "n";
              action = "<cmd>Telescope builtin<CR>";
              desc = "[S]earch [S]elect Telescope";
            }
            {
              key = "<leader>sw";
              mode = "n";
              action = "<cmd>Telescope grep_string<CR>";
              desc = "[S]earch current [W]ord";
            }
            {
              key = "<leader>sg";
              mode = "n";
              action = "<cmd>Telescope live_grep<CR>";
              desc = "[S]earch by [G]rep";
            }
            {
              key = "<leader>sd";
              mode = "n";
              action = "<cmd>Telescope diagnostics<CR>";
              desc = "[S]earch [D]iagnostics";
            }
            {
              key = "<leader>sr";
              mode = "n";
              action = "<cmd>Telescope resume<CR>";
              desc = "[S]earch [R]esume";
            }
            {
              key = "<leader>s.";
              mode = "n";
              action = "<cmd>Telescope oldfiles<CR>";
              desc = "[S]earch Recent Files";
            }
            {
              key = "<leader><leader>";
              mode = "n";
              action = "<cmd>Telescope buffers<CR>";
              desc = "Find existing buffers";
            }
            {
              key = "<leader>/";
              mode = "n";
              action = "<cmd>Telescope current_buffer_fuzzy_find<CR>";
              desc = "Fuzzy search in current buffer";
            }
            {
              key = "<Esc><Esc>";
              mode = "t";
              action = "<C-\\><C-n>";
              desc = "Exit terminal mode";
            }
          ];

          lsp = {
            enable = true;
            lightbulb.enable = true;
            trouble.enable = true;
            servers.nil.settings.nil = {
              formatting.command = [ "${lib.getExe nixfmt}" ];
              nix.flake = {
                autoArchive = true;
                autoEvalInputs = true;
              };
            };
          };

          theme = {
            enable = true;
            default = "catppuccin";
            themes.catppuccin = {
              enable = true;
              setupOpts.style = "frappe";
              setupOpts.transparent = true;
            };

            catppuccin.integrations = {
              fidget.enable = true;
              gitsigns.enable = true;
              noice.enable = true;
              notify.enable = true;
              telescope.enable = true;
              treesitter_context.enable = true;
              which_key.enable = true;
            };
          };

          languages = {
            enableDAP = true;
            enableExtraDiagnostics = true;
            enableFormat = true;
            enableTreesitter = true;
            bash.enable = true;
            css.enable = true;
            go.enable = true;
            html.enable = true;
            lua.enable = true;
            markdown.enable = true;
            nix.enable = true;
            python.enable = true;
            rust.enable = true;
            typescript.enable = true;
            yaml.enable = true;
          };

          utility.sleuth.enable = true;
          mini.icons.enable = true;
          # Upstream nvf bug (modules/plugins/languages/go.nix): the
          # nvim-dap-go lazy spec sets setupModule = "nvim-dap", but the
          # plugin's Lua module is `dap-go` (leoluz/nvim-dap-go), so the
          # generated after-hook runs require("nvim-dap") and throws
          # "module 'nvim-dap' not found". Force the correct module
          # until upstream fixes it; setupOpts ({delve.path}) already
          # matches dap-go's expected config shape.
          lazy.plugins.nvim-dap-go.setupModule = lib.mkForce "dap-go";
          statusline.lualine.enable = true;
          telescope.enable = true;
          autocomplete.blink-cmp = {
            enable = true;
            # nvf turns these into explicit <Tab>/<S-Tab> bindings that
            # override the super-tab preset's <Tab> (select_and_accept)
            # with a cycle-only select_next — which is why Tab appeared to
            # skip the first item instead of completing it. Null them so
            # the preset owns <Tab> (completes the first/selected item).
            # Cycling is still on <Down>/<Up>/<C-n>/<C-p>.
            mappings = {
              next = null;
              previous = null;
            };
            setupOpts = {
              signature.enabled = true;

              completion = {
                list.selection = {
                  preselect = false;
                  auto_insert = false;
                };
                list.cycle = {
                  from_bottom = true;
                  from_top = true;
                };
                ghost_text = {
                  enabled = true;
                  show_with_selection = true;
                  show_without_selection = false;
                  show_with_menu = true;
                  show_without_menu = false;
                };
              };

              keymap = {
                preset = "super-tab";
                "<CR>" = [
                  "accept"
                  "fallback"
                ];
              };
            };
          };
          binds.whichKey.enable = true;
          git.enable = true;
        };
      }
      {
        # Inline completions via OpenCode Go (OpenAI-compatible chat endpoint).
        # These are chat models, not FIM models, so thinking is disabled to
        # keep latency usable. Go requires an x-opencode-session header.
        config.vim.startPlugins = [
          pkgs.vimPlugins.plenary-nvim
          pkgs.vimPlugins.minuet-ai-nvim
        ];
        config.vim.luaConfigRC.minuet = ''
          require("minuet").setup({
            provider = "openai_compatible",
            request_timeout = 4,
            throttle = 600,
            debounce = 300,
            n_completions = 1,
            context_window = 8000,
            provider_options = {
              openai_compatible = {
                name = "OpenCode Go",
                end_point = "https://opencode.ai/zen/go/v1/chat/completions",
                api_key = "OPENCODE_API_KEY",
                model = "deepseek-v4.1-flash",
                stream = true,
                optional = {
                  max_tokens = 128,
                  temperature = 0,
                  thinking = { type = "disabled" },
                },
                transform = {
                  function(d)
                    d.headers["x-opencode-session"] = "nvim-minuet"
                    return d
                  end,
                },
              },
            },
            virtualtext = {
              auto_trigger_ft = { "*" },
              auto_trigger_ignore_ft = {
                "gitcommit", "jjdescription", "markdown", "text", "help", "TelescopePrompt", "",
              },
              keymap = {
                accept = "<C-y>",
                accept_line = "<C-l>",
                next = "<C-]>",
                prev = "<C-\\>",
                dismiss = "<C-e>",
              },
            },
          })
        '';
      }
    ];
  };
in

ourLib.mkWrappedProgram pkgs {
  name = "toyvo-neovim";
  package = nvfConfig.neovim;
  binaryName = "nvim";
  runtimeDeps = [
    git
    ripgrep
    fd
    nil
    nixfmt
    lua-language-server
    rust-analyzer
    typescript-language-server
    bash-language-server
    yaml-language-server
    tree-sitter
    marksman
    vscode-langservers-extracted
    pyright
    gopls
  ];
  extraBinaries = [
    "vi"
    "vim"
  ];
}
