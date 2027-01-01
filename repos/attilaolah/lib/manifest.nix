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
    "panoramax-website"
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
      "geopic-tag-reader"
      "geovisio"
      # keep-sorted end
    ];
    libraries = [
      # keep-sorted start
      "flask-executor"
      "geojson-pydantic"
      "pygeofilter"
      "pygeoif"
      "rfeed"
      "sgblur"
      "types-pexpect"
      # keep-sorted end
    ];
  };

  upstream = {
    packages = [
      # keep-sorted start
      "bitbucket-cli" # PR #343292
      "dukpy" # PR #567590
      "headroom" # PR #569784
      "markdown-to-confluence" # PR #567590
      "mcp-atlassian" # PR #567590
      # keep-sorted end
    ];
    python.darwinLibraries = ["pyobjc-framework-SystemConfiguration"]; # PR #567590
    python.libraries = [
      # keep-sorted start
      "dukpy" # PR #567590
      "markdown-to-confluence" # PR #567590
      "pypac" # PR #567590
      "qrcode" # PR #6789
      # keep-sorted end
    ];
  };
}
