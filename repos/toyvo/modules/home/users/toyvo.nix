{
  config,
  lib,
  pkgs,
  system,
  inputs,
  ...
}:
let
  cfg = config.nixcfg;
  # ssh signing (git + jj) expects `.pub`-sibling layout: jj derives the
  # private key by stripping `.pub`. Secretspec's `_PUB` naming breaks
  # that, so expose a stable dot-convention farm regardless of which
  # backend (secretspec) supplies the key material. The farm
  # holds normalized copies (see activation below): OpenSSH rejects
  # keys with a leading blank line, CRLF, trailing spaces, or a missing
  # final newline — all possible in vault-sourced PEM values.
  signingKeyDir = "${config.home.homeDirectory}/.local/state/secretspec-keys";
  farmKeys = [
    "TANGLED_TOYVO_AUTH_MLDSA44_ED25519"
    "TANGLED_TOYVO_AUTH_MLDSA44_ED25519_PUB"
    "GITHUB_TOYVO_AUTH_RSA4096"
    "GITHUB_TOYVO_AUTH_RSA4096_PUB"
    "GIT_TOYVO_SIGN_MLDSA44_ED25519"
    "GIT_TOYVO_SIGN_MLDSA44_ED25519_PUB"
    "SSH_TOYVO_AUTH_MLDSA44_ED25519"
    "SSH_TOYVO_AUTH_MLDSA44_ED25519_PUB"
  ];
  awkNormalize = ''{sub(/\r$/,""); sub(/[[:space:]]+$/,"")} NR==1{sub(/^[[:space:]]+/,"")} !found && $0==""{next} {found=1; print}'';
  farmCopyScript = lib.concatMapStringsSep "\n" (
    name:
    let
      key_name = lib.pipe name [
        lib.toLower
        (x: if lib.hasSuffix "_pub" x then "${lib.removeSuffix "_pub" x}.pub" else x)
      ];
    in
    ''
      run rm -f ${signingKeyDir}/${key_name}
      run ${lib.getExe pkgs.gawk} '${awkNormalize}' ${
        config.services.secretspec.secrets.${name}.path
      } > ${signingKeyDir}/${key_name}
      run chmod 0400 ${signingKeyDir}/${key_name}
    ''
  ) farmKeys;
in
{
  imports = [
    ../catppuccin.nix
    ../gui.nix
    ../shells.nix
    ../session.nix
    ../programs/git.nix
    ../programs/herdr.nix
    ../programs/jujutsu.nix
    ../programs/infinity.nix
    ../programs/pi.nix
    ../programs/ssh.nix
    ../programs/editors/helix.nix
    ../programs/editors/opencode.nix
    ../programs/editors/zed.nix
    ../programs/terminals/ghostty.nix
  ];

  options.nixcfg.users.toyvo.enable = lib.mkEnableOption "Enable toyvo profile";

  config = lib.mkIf cfg.users.toyvo.enable {
    home = {
      # nixpkgs secretspec, unless the HM secretspec module is enabled —
      # it installs the flake package itself, and two versions in one
      # buildEnv profile conflict on bin/secretspec.
      packages =
        with pkgs;
        [
          ast-grep
          (pkgs.callPackage ../../../pkgs/toyvo-neovim { })
          (pkgs.callPackage ../../../pkgs/infinity-agent-cli { }).infinity-agent-cli
          proton-pass-cli
          ripgrep
        ]
        # nc for the SSH Match-exec fallback probes below (Darwin
        # ships /usr/bin/nc; netcat-openbsd is badPlatforms = darwin).
        ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
          pkgs.netcat-openbsd
        ]
        ++ lib.optionals (!(config.services ? secretspec && config.services.secretspec.enable)) [
          pkgs.secretspec
        ];
      # Normalized real copies of private keys (+ signing pubkey). Must
      # run after the secretspec refresh materialized the source files.
      activation.secretspec-keys = lib.hm.dag.entryAfter [ "secretspec" ] ''
        run mkdir -p ${signingKeyDir}
        ${farmCopyScript}
      '';
      sessionVariables.EDITOR = "nvim";
    };
    programs = {
      bash.initExtra = ''
        if [ -e ${config.services.secretspec.templates."shell-secrets.env".path} ]; then
          set -a
          source ${config.services.secretspec.templates."shell-secrets.env".path}
          set +a
        fi
      '';
      beets = {
        enable = pkgs.stdenv.hostPlatform.isLinux;
        # discogs-client (beets dep) fails the new python metadata
        # check upstream; pin beets from a scope with the check off
        # for it (HM pkgs overlays don't reliably reach this drv).
        package =
          (pkgs.python3Packages.overrideScope (
            pyfinal: pyprev: {
              discogs-client = pyprev.discogs-client.overrideAttrs (_: {
                dontCheckPythonMetadata = true;
              });
            }
          )).beets;
        settings = {
          plugins = [
            "fetchart"
            "embedart"
          ];
          import.move = true;
          replace = {
            # Replace bad characters with _
            # prohibited in many filesystem paths
            "[<>:\\?\\*\\|]" = "_";
            # double quotation mark "
            "\\\"" = "_";
            # path separators: \ or /
            "[\\\\/]" = "_";
            # starting and closing periods
            "^\\." = "_";
            "\\.$" = "_";
            # control characters
            "[\\x00-\\x1f]" = "_";
            # dash at the start of a filename (causes command line ambiguity)
            "^-" = "_";
            # Replace bad characters with nothing
            # starting and closing whitespace
            "\\s+$" = "";
            "^\\s+" = "";
            # Use simple single quote
            "’" = "'";
          };
          paths = {
            default = "$albumartist/$album%aunique{} ($year)/$albumartist - $album - $track - $title";
            singleton = "Non-Album/$artist/$title";
            comp = "Compilations/$album%aunique{}/$track $title";
          };
          match.preferred = {
            countries = [ "US" ];
            media = [ "Digital Media|File" ];
            original_year = true;
          };
        };
      };
      direnv = {
        enable = true;
        nix-direnv.enable = true;
      };
      fish.interactiveShellInit = ''
        if test -e ${config.services.secretspec.templates."shell-secrets.env".path}
          sourceenv ${config.services.secretspec.templates."shell-secrets.env".path} > /dev/null 2>&1
        end
      '';
      git = {
        enable = true;
        signing = {
          key = "${signingKeyDir}/git_toyvo_sign_mldsa44_ed25519.pub";
          format = "ssh";
          signByDefault = true;
        };
        settings.user = {
          name = "Collin Diekvoss";
          email = "Collin@Diekvoss.com";
        };
      };
      helix.enable = true;
      herdr = {
        enable = true;
        mutableSettings = true;
        settings = {
          terminal.default_shell = lib.getExe pkgs.fish;
          ui = {
            toast.delivery = "herdr";
            status_indicators = "symbols";
          };
        };
      };
      herdr-core = {
        enable = true;
        mutableSettings = true;
        settings.shell = [ (lib.getExe pkgs.fish) ];
      };
      jujutsu = {
        enable = true;
        aiDescribe.enable = true;
        settings = {
          user = {
            name = "Collin Diekvoss";
            email = "Collin@Diekvoss.com";
          };
          ui.default-command = "st";
          signing = {
            backend = "ssh";
            behavior = "own";
            key = "${signingKeyDir}/git_toyvo_sign_mldsa44_ed25519.pub";
          };
        };
      };
      man.package = pkgs.man;
      nix-index-database.comma.enable = true;
      opencode = {
        enable = true;
        settings.mcp.github-toyvo = {
          type = "remote";
          enabled = true;
          url = "https://api.githubcopilot.com/mcp";
          headers.Authorization = "Bearer {file:${config.services.secretspec.secrets.GITHUB_TOYVO_PAT.path}}";
        };
      };
      pi-coding-agent = {
        enable = true;
        extraPackages = with pkgs; [
          nodejs
          bun
        ];
        mcpServers.github-toyvo = {
          url = "https://api.githubcopilot.com/mcp";
          headers.Authorization = "!echo Bearer $(cat ${config.services.secretspec.secrets.GITHUB_TOYVO_PAT.path})";
        };
        mcpServers.rea = {
          type = "stdio";
          command = "npx";
          args = [
            "-y"
            "rea-agents@6.5.0"
            "mcp"
          ];
        };
      };
      ssh =
        let
          identityConfig = {
            IdentitiesOnly = "yes";
            IdentityFile = [
              "${signingKeyDir}/ssh_toyvo_auth_mldsa44_ed25519"
            ];
          };
          # SSH host with fallback: a Match block probes the internal
          # name with a 1s nc connect; if that fails (unresolvable or
          # unreachable, e.g. off-LAN) the following Host block's
          # NetBird name is used. First obtained HostName wins, so the
          # Match block must precede its fallback (entryBefore).
          # CanonicalDomains can't do this: it only appends suffixes
          # to the typed alias, so it cannot express stems that
          # differ between the internal and NetBird names (oracle ->
          # oracle-cloud-nixos.*, macmini-intel ->
          # macmini-intel-nixos.netbird.cloud).
          mkSshHost =
            {
              name,
              internal,
              fallback,
              port ? 22,
              user ? "toyvo",
              identityFile ? "${signingKeyDir}/ssh_toyvo_auth_mldsa44_ed25519",
              extra ? { },
            }:
            let
              identity = {
                IdentitiesOnly = "yes";
                IdentityFile = [ identityFile ];
              };
            in
            {
              "${name}" = lib.hm.dag.entryBefore [ "${name}-fallback" ] (
                identity
                // {
                  header = ''Match host ${name} exec "nc -z -w 1 ${internal} ${toString port}"'';
                  User = user;
                  HostName = internal;
                  Port = toString port;
                }
                // extra
              );
              "${name}-fallback" =
                identity
                // {
                  header = "Host ${name}";
                  User = user;
                  HostName = fallback;
                  Port = toString port;
                }
                // extra;
            };
        in
        {
          enable = true;
          settings = {
            "github.com" = {
              User = "git";
              HostName = "github.com";
              IdentitiesOnly = "yes";
              IdentityFile = [
                "${signingKeyDir}/github_toyvo_auth_rsa4096"
              ];
            };
            "steamdeck-nixos" = identityConfig // {
              User = "toyvo";
              HostName = "steamdeck-nixos.internal";
            };
            "windows-desktop" = identityConfig // {
              User = "toyvo";
              HostName = "windows-desktop.internal";
            };
            "10.1.0.*" = identityConfig;
          }
          // mkSshHost {
            name = "knot.toyvo.dev";
            # LAN: straight to the router relay IP (no LAN DNS override
            # for knot.toyvo.dev — the spindle guest DNS proxy strips
            # private answers, breaking clones).
            internal = "10.1.0.1";
            # Off-LAN fallback: the nas's NetBird IP, where the knot
            # itself listens on :22. NOT knot.toyvo.dev (Cloudflare-
            # proxied, HTTPS only) and NOT the router's NetBird IP
            # (100.89.60.4:22 is NetBird's JWT SSH server, not the
            # router's port-22 relay to the nas).
            fallback = "100.89.162.33";
            user = "toyvo.dev";
            identityFile = "${signingKeyDir}/tangled_toyvo_auth_mldsa44_ed25519";
            # Same known_hosts entry whichever path answered.
            extra = {
              HostKeyAlias = "knot.toyvo.dev";
            };
          }
          // mkSshHost {
            name = "macmini-intel";
            internal = "macmini-intel.internal";
            fallback = "macmini-intel-nixos.netbird.cloud";
          }
          // mkSshHost {
            name = "macmini-m1";
            internal = "macmini-m1.internal";
            fallback = "macmini-m1.netbird.cloud";
          }
          // mkSshHost {
            name = "nas";
            internal = "nas.internal";
            fallback = "nas.netbird.cloud";
            # nas sshd moved to 2222 when the knot took port 22 (2026-12-24)
            port = 2222;
          }
          // mkSshHost {
            name = "framework";
            internal = "framework.internal";
            fallback = "framework.netbird.cloud";
          }
          // mkSshHost {
            name = "oracle";
            internal = "oracle-cloud-nixos.internal";
            fallback = "oracle-cloud-nixos.netbird.cloud";
          }
          // mkSshHost {
            name = "protectli";
            internal = "protectli.internal";
            fallback = "protectli.netbird.cloud";
          }
          // mkSshHost {
            name = "router";
            internal = "router.internal";
            fallback = "router.netbird.cloud";
            port = 2222;
          };
        };
      zed-editor.enable = cfg.gui.enable;
      zsh.initContent = ''
        if [ -e ${config.services.secretspec.templates."shell-secrets.env".path} ]; then
          set -a
          source ${config.services.secretspec.templates."shell-secrets.env".path}
          set +a
        fi
      '';
    };
    services.easyeffects.enable = pkgs.stdenv.hostPlatform.isLinux && cfg.gui.enable;
    services.secretspec.templates."shell-secrets.env".content = ''
      HF_TOKEN=${config.services.secretspec.secrets.HF_TOKEN.placeholder}
      OPENCODE_API_KEY=${config.services.secretspec.secrets.OPENCODE_API_KEY.placeholder}
      OPENROUTER_API_KEY=${config.services.secretspec.secrets.OPENROUTER_API_KEY.placeholder}
      ZED_OPEN_AI_COMPATIBLE_EDIT_PREDICTION_API_KEY=${config.services.secretspec.secrets.OPENCODE_API_KEY.placeholder}
    '';
  };
}
