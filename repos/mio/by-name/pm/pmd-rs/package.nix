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
  version = "0.1.0-unstable-2027-01-01";

  src = fetchFromGitHub {
    owner = "portable-markdown";
    repo = "pmd-rs";
    rev = "764d51909deb469487920152757fa41a2289805b";
    hash = "sha256-bvZ7WygoxzDn6gLMl9PTpEm8KAU1TQS/k3tyuK15dMo=";
    # The upstream tests use fixtures from the specification repository.
    fetchSubmodules = true;
  };

  cargoHash = "sha256-lL9OJxtLpqZQ65yrlymlbjF9F8V9IRLbkTYdLFpLgP0=";
  cargoBuildFlags = [
    "-p"
    "portable-markdown"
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
