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
  version = "0.1.0-unstable-2026-12-30";

  src = fetchFromGitHub {
    owner = "portable-markdown";
    repo = "pmd-rs";
    rev = "d4ae642f36f30db8d8a5483a27bd67fcb0660cd8";
    hash = "sha256-MYM6JZ76dS6CRSNTDJJEezC0y4jtRMX+0QmRUAkfX/I=";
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
