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
  # Dual-source secret paths: prefer Home Manager SecretSpec when it is
  # enabled (Protectli pilot), fall back to sops-nix everywhere else. The
  # `?` guard keeps hosts that don't import the secretspec HM module working.
  secretPath =
    ssName: sopsName:
    if config.services ? secretspec && config.services.secretspec.enable then
      config.services.secretspec.secrets.${ssName}.path
    else
      config.sops.secrets.${sopsName}.path;
  # ssh signing (git + jj) expects `.pub`-sibling layout: jj derives the
  # private key by stripping `.pub`. Secretspec's `_PUB` naming breaks
  # that, so expose a stable dot-convention farm regardless of which
  # backend (sops or secretspec) supplies the key material. The farm
  # holds normalized copies (see activation below): OpenSSH rejects
  # keys with a leading blank line, CRLF, trailing spaces, or a missing
  # final newline — all possible in vault-sourced PEM values.
  signingKeyDir = "${config.home.homeDirectory}/.local/state/secretspec-keys";
  signingKeyPub = "${signingKeyDir}/git_toyvo_sign_rsa4096.pub";
  farmSecretPath =
    ssName: sopsName:
    if config.services ? secretspec && config.services.secretspec.enable then
      "${signingKeyDir}/${ssName}"
    else
      config.sops.secrets.${sopsName}.path;
  # SSH auth keys keep their secretspec names in the farm. The signing
  # key is handled separately below: its farm names must be lowercase
  # dot-convention (`git_toyvo_sign_rsa4096`[.pub]) for jj's stripping.
  farmKeys = [
    "GITHUB_TOYVO_AUTH_RSA4096"
    "GITHUB_TOYVO_AUTH_MLDSA44_ED25519"
    "SSH_TOYVO_AUTH_MLDSA44_ED25519"
  ];
  awkNormalize = ''{sub(/\r$/,""); sub(/[[:space:]]+$/,"")} NR==1{sub(/^[[:space:]]+/,"")} !found && $0==""{next} {found=1; print}'';
  farmCopyScript = lib.concatMapStringsSep "\n" (name: ''
    run rm -f ${signingKeyDir}/${name}
    run ${lib.getExe pkgs.gawk} '${awkNormalize}' ${secretPath name (lib.toLower name)} > ${signingKeyDir}/${name}
    run chmod 0400 ${signingKeyDir}/${name}
  '') farmKeys;
in
{
  imports = [
    ../catppuccin.nix
    ../gui.nix
    ../shells.nix
    ../session.nix
    ../sops.nix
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
          sops
        ]
        ++ lib.optionals (!(config.services ? secretspec && config.services.secretspec.enable)) [
          pkgs.secretspec
        ];
      # Normalized real copies of private keys (+ signing pubkey). Must
      # run after whichever backend (secretspec refresh / sops-nix)
      # materialized the source files.
      activation.secretspec-keys =
        lib.hm.dag.entryAfter
          (
            [ "sops-nix" ]
            ++ lib.optional (config.services ? secretspec && config.services.secretspec.enable) "secretspec"
          )
          ''
            run mkdir -p ${signingKeyDir}
            ${farmCopyScript}
            run rm -f ${signingKeyDir}/git_toyvo_sign_rsa4096
            run ${lib.getExe pkgs.gawk} '${awkNormalize}' ${secretPath "GIT_TOYVO_SIGN_RSA4096" "git_toyvo_sign_rsa4096"} > ${signingKeyDir}/git_toyvo_sign_rsa4096
            run chmod 0400 ${signingKeyDir}/git_toyvo_sign_rsa4096
            run rm -f ${signingKeyPub}
            run ${lib.getExe pkgs.gawk} '${awkNormalize}' ${secretPath "GIT_TOYVO_SIGN_RSA4096_PUB" "git_toyvo_sign_rsa4096.pub"} > ${signingKeyPub}
            run chmod 0400 ${signingKeyPub}
          '';
      sessionVariables.EDITOR = "nvim";
    };
    programs = {
      bash.initExtra = ''
        if [ -e ${config.sops.templates."shell-secrets.env".path} ]; then
          set -a
          source ${config.sops.templates."shell-secrets.env".path}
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
        if test -e ${config.sops.templates."shell-secrets.env".path}
          sourceenv ${config.sops.templates."shell-secrets.env".path} > /dev/null 2>&1
        end
      '';
      git = {
        enable = true;
        signing = {
          # TODO: when github/forgejo/tangled all support pq signing/auth keys
          # key = config.sops.secrets."git_toyvo_sign_mldsa44_ed25519.pub".path;
          key = signingKeyPub;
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
            # key = config.sops.secrets."git_toyvo_sign_mldsa44_ed25519.pub".path;
            key = signingKeyPub;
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
          headers.Authorization = "Bearer {file:${secretPath "GITHUB_TOYVO_PAT" "github_toyvo_pat"}}";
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
          headers.Authorization = "!echo Bearer $(cat ${secretPath "GITHUB_TOYVO_PAT" "github_toyvo_pat"})";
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
              (farmSecretPath "SSH_TOYVO_AUTH_MLDSA44_ED25519" "ssh_toyvo_auth_mldsa44_ed25519")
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
                (farmSecretPath "GITHUB_TOYVO_AUTH_RSA4096" "github_toyvo_auth_rsa4096")
                (farmSecretPath "GITHUB_TOYVO_AUTH_MLDSA44_ED25519" "github_toyvo_auth_mldsa44_ed25519")
              ];
            };
            "git.toyvo.dev" = {
              User = "forgejo";
              HostName = "git.toyvo.dev";
              IdentitiesOnly = "yes";
              IdentityFile = [
                (farmSecretPath "GITHUB_TOYVO_AUTH_RSA4096" "github_toyvo_auth_rsa4096")
                (farmSecretPath "GITHUB_TOYVO_AUTH_MLDSA44_ED25519" "github_toyvo_auth_mldsa44_ed25519")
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
        if [ -e ${config.sops.templates."shell-secrets.env".path} ]; then
          set -a
          source ${config.sops.templates."shell-secrets.env".path}
          set +a
        fi
      '';
    };
    services.easyeffects.enable = pkgs.stdenv.hostPlatform.isLinux && cfg.gui.enable;
    sops = {
      secrets = {
        github_toyvo_pat = { };
        "git_toyvo_sign_rsa4096.pub".mode = "0644";
        git_toyvo_sign_rsa4096.mode = "0600";
        "github_toyvo_auth_rsa4096.pub".mode = "0644";
        github_toyvo_auth_rsa4096.mode = "0600";
        "git_toyvo_sign_mldsa44_ed25519.pub".mode = "0644";
        git_toyvo_sign_mldsa44_ed25519.mode = "0600";
        "github_toyvo_auth_mldsa44_ed25519.pub".mode = "0644";
        github_toyvo_auth_mldsa44_ed25519.mode = "0600";
        "ssh_toyvo_auth_mldsa44_ed25519.pub".mode = "0644";
        ssh_toyvo_auth_mldsa44_ed25519.mode = "0600";
        opencode_api_key = { };
        openrouter_api_key = { };
        hf_token = { };
      };
      templates = {
        "shell-secrets.env".content = ''
          HF_TOKEN=${config.sops.placeholder.hf_token}
          OPENCODE_API_KEY=${config.sops.placeholder.opencode_api_key}
          OPENROUTER_API_KEY=${config.sops.placeholder.openrouter_api_key}
          ZED_OPEN_AI_COMPATIBLE_EDIT_PREDICTION_API_KEY=${config.sops.placeholder.opencode_api_key}
        '';
      };
    };
  };
}
