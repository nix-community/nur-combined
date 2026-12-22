{
  lib,
  buildGoModule,
  fetchFromGitHub,
  installShellFiles,
  coreutils,
  lld,
  nix-update-script,
  nixosTests,
  withCGO ? false,
}:
let
  version = "1.14.10-lx.60";
in
import ./common.nix {
  inherit
    lib
    buildGoModule
    installShellFiles
    coreutils
    lld
    nix-update-script
    nixosTests
    version
    withCGO
    ;

  pname = "sing-box-lx";
  homepage = "https://github.com/Leadaxe/sing-box-lx";
  description = "Universal proxy platform with XHTTP, AmneziaWG, MASQUE and observability extras";
  src = fetchFromGitHub {
    owner = "Leadaxe";
    repo = "sing-box-lx";
    tag = "v${version}";
    hash = "sha256-LRP3XKwANSW4JrUmVhOI16wLkgqUJn0hERH/2ebHSsU=";
    # go.mod replaces 4 modules with local fork submodules
    # (wireguard-go/sing-tun/gvisor/utls), so the source must
    # include submodules, like the fork's own CI clone does.
    fetchSubmodules = true;
  };
  vendorHash = "sha256-X3bJa6gQ8PQ1bFcH8pcO+sn+5rW9IZ0mAjvQlNAAQQc=";
  # canonical desktop tag set from Makefile.lx (LX_TAGS).
  baseTags = [
    "with_gvisor"
    "with_quic"
    "with_dhcp"
    "with_wireguard"
    "with_utls"
    "with_clash_api"
    "with_xhttp"
    "with_awg"
    "with_lx_command"
    "with_lxd"
    "with_openvpn"
    "with_openconnect"
    "with_lx_chain"
    "with_tailscale"
    "with_trusttunnel"
    "with_lx_impair"
  ];

  # Stable-only path: the regex drops -rc.* before nix-update compares
  # versions, and --use-github-releases sees every release page instead of
  # just the ten entries in releases.atom.
  updateExtraArgs = [
    "--version"
    "stable"
    "--use-github-releases"
    "--version-regex"
    "^v(\\d+(?:\\.\\d+)+-lx\\.\\d+)$"
    "--override-filename"
    "pkgs/sing-box/lx.nix"
  ];
}
