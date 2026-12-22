{
  lib,
  fetchFromGitHub,
  rustPlatform,
  writeShellApplication,
  nix-update,
  gnused,
}:

rustPlatform.buildRustPackage {
  pname = "pmd-rs";
  version = "0.1.0-unstable-2026-12-21";

  src = fetchFromGitHub {
    owner = "portable-markdown";
    repo = "pmd-rs";
    rev = "d2d8b89101725925fecb42447e7e737c010c9bab";
    hash = "sha256-8KkbmGkcP11RUWzwHrnOQJaP/PLnn7iEfv3v6J8s/24=";
    # The upstream tests use fixtures from the specification repository.
    fetchSubmodules = true;
  };

  cargoHash = "sha256-wPG2+vxFOj2akHPCg+kU4VnawxrRC9+q2v7fFfWWcBM=";
  cargoBuildFlags = [
    "-p"
    "pmd-cli"
  ];

  passthru.updateScript = writeShellApplication {
    name = "update-pmd-rs";
    runtimeInputs = [
      nix-update
      gnused
    ];
    text = ''
      package=by-name/pm/pmd-rs/package.nix
      original=$(<"$package")
      base=$(sed -nE 's/^  version = "([^-]+)-unstable-.*/\1/p' <<< "$original")
      trap 'printf "%s\n" "$original" > "$package"' ERR
      nix-update --flake --version=branch=main pmd-rs "$@"
      # Without release tags nix-update uses 0 as the base version.
      sed -i "s/^  version = \"0-unstable-/  version = \"$base-unstable-/" "$package"
    '';
  };

  meta = {
    description = "Reference implementation of Portable Markdown with PDF and SVG export";
    homepage = "https://github.com/portable-markdown/pmd-rs";
    license = lib.licenses.mit;
    mainProgram = "pmd";
  };
}
