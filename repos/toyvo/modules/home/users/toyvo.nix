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
  # backend (sops or secretspec) supplies the key material. The farm
  # holds normalized copies (see activation below): OpenSSH rejects
  # keys with a leading blank line, CRLF, trailing spaces, or a missing
  # final newline — all possible in vault-sourced PEM values.
  signingKeyDir = "${config.home.homeDirectory}/.local/state/secretspec-keys";
  # SSH auth keys keep their secretspec names in the farm. The signing
  # key is handled separately below: its farm names must be lowercase
  # dot-convention (`git_toyvo_sign_rsa4096`[.pub]) for jj's stripping.
  farmKeys = [
    "GITHUB_TOYVO_AUTH_MLDSA44_ED25519"
    "GITHUB_TOYVO_AUTH_MLDSA44_ED25519_PUB"
    "GITHUB_TOYVO_AUTH_RSA4096"
    "GITHUB_TOYVO_AUTH_RSA4096_PUB"
    "GIT_TOYVO_SIGN_MLDSA44_ED25519"
    "GIT_TOYVO_SIGN_MLDSA44_ED25519_PUB"
    "GIT_TOYVO_SIGN_RSA4096"
    "GIT_TOYVO_SIGN_RSA4096_PUB"
    "SSH_TOYVO_AUTH_MLDSA44_ED25519"
    "SSH_TOYVO_AUTH_MLDSA44_ED25519_PUB"
  ];
  awkNormalize = ''{sub(/\r$/,""); sub(/[[:space:]]+$/,"")} NR==1{sub(/^[[:space:]]+/,"")} !found && $0==""{next} {found=1; print}'';
  farmCopyScript = lib.concatMapStringsSep "\n" (name: let
    key_name = lib.pipe name [
    lib.toLower
    (x: if lib.hasSuffix "_pub" x then "${lib.removeSuffix "_pub" x}.pub" else x)
  ];
  in
    ''
    run rm -f ${signingKeyDir}/${key_name}
    run ${lib.getExe pkgs.gawk} '${awkNormalize}' ${config.services.secretspec.secrets.${name}.path} > ${signingKeyDir}/${key_name}
    run chmod 0400 ${signingKeyDir}/${key_name}
  '') farmKeys;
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
          # TODO: when github/forgejo/tangled all support pq signing/auth keys
          # key = config.services.secretspec.secrets.GIT_TOYVO_SIGN_MLDSA44_ED25519.path;
          key = "${signingKeyDir}/git_toyvo_sign_rsa4096.pub";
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
            # TODO: when github/forgejo/tangled all support pq signing/auth keys
            # key = config.services.secretspec.secrets.GIT_TOYVO_SIGN_MLDSA44_ED25519.path;
            key = "${signingKeyDir}/git_toyvo_sign_rsa4096.pub";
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
                "${signingKeyDir}/github_toyvo_auth_mldsa44_ed25519"
              ];
            };
            "knot.toyvo.dev" = {
              User = "toyvo.dev";
              HostName = "knot.toyvo.dev";
              IdentitiesOnly = "yes";
              Port = "22";
              IdentityFile = [
                "${signingKeyDir}/github_toyvo_auth_mldsa44_ed25519"
              ];
            };
            "macmini-intel" = identityConfig // {
              User = "toyvo";
              HostName = "macmini-intel.internal";
            };
            "macmini-m1" = identityConfig // {
              User = "toyvo";
              HostName = "macmini-m1.internal";
            };
            "nas" = identityConfig // {
              User = "toyvo";
              HostName = "nas.internal";
              # nas sshd moved to 2222 when the knot took port 22 (2026-12-24)
              Port = "2222";
            };
            "framework" = identityConfig // {
              User = "toyvo";
              HostName = "framework.internal";
            };
            "oracle" = identityConfig // {
              User = "toyvo";
              HostName = "oracle-cloud-nixos.internal";
            };
            "protectli" = identityConfig // {
              User = "toyvo";
              HostName = "protectli.internal";
            };
            "router" = identityConfig // {
              User = "toyvo";
              HostName = "router.internal";
              Port = "2222";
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
