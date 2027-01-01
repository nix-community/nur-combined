{
  byNameDir = ../pkgs/by-name;
  sourcesFile = ../_sources/generated.nix;

  packages = [
    # keep-sorted start
    "agent-deck"
    "bitbucket-mcp"
    "bosun"
    "catppuccin-atuin"
    "catppuccin-foot"
    "catppuccin-fzf"
    "gcf-proxy"
    "gnfinder"
    "gnparser"
    "kubernetes-mcp-server"
    "opencode-model-router"
    "sonarqube-mcp-server"
    "teamcity-mcp"
    # keep-sorted end
  ];

  platformPackages.coderabbit = [
    # keep-sorted start
    "aarch64-darwin"
    "x86_64-linux"
    # keep-sorted end
  ];

  python = {
    applicationModules = [
      # keep-sorted start
      "dukpy"
      "markdown-to-confluence"
      # keep-sorted end
    ];
    applications = [
      # keep-sorted start
      "mcp-atlassian"
      # keep-sorted end
    ];
    darwinNixpkgsLibraries = [
      # keep-sorted start
      "pyobjc-framework-SystemConfiguration"
      # keep-sorted end
    ];
    libraries = [
      # keep-sorted start
      "pypac"
      "sgblur"
      "types-pexpect"
      # keep-sorted end
    ];
  };

  upstream = {
    packages = [
      # keep-sorted start
      "bitbucket-cli" # PR #343292
      "headroom" # PR #569784
      # keep-sorted end
    ];
    python.libraries = [
      # keep-sorted start
      "qrcode" # PR #6789
      # keep-sorted end
    ];
  };
}
