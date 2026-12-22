{ callPackage }:

# From-source VS Code built from upstream microsoft/vscode (Code - OSS
# product configuration), using the same build machinery as `vscodium`.
callPackage ../vscodium/package.nix {
  pname = "vscode";
  branding = "vscode";
  description = "Open source VS Code build from microsoft/vscode source (Code - OSS)";
}
