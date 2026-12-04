{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  git,
  nix,
  nix-update-script,
  python3,
  writeShellApplication,
  zfs,
}:

rustPlatform.buildRustPackage {
  pname = "zfs-dedup";
  version = "0.1.0-unstable-2026-12-01";

  src = fetchFromGitHub {
    owner = "Mic92";
    repo = "zfs-dedup";
    rev = "5bd801b12d90efe750442ea476e702c1e511f8d5";
    hash = "sha256-HzGSIiEqDAr5Lt7/0dEFGzpVijJrBGOcea9BQWI0FGc=";
  };

  cargoHash = "sha256-W47czR1201q263CFPLl9A8PcyjwCbxvpv0qwfNoNRlI=";

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ''
    wrapProgram "$out/bin/zfs-dedup" \
      --suffix PATH : ${lib.makeBinPath [ zfs ]}
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-zfs-dedup";
    runtimeInputs = [
      git
      nix
      python3
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="zfs-dedup"
      if [[ $# -eq 0 ]]; then
        system=$(nix eval --impure --raw --expr builtins.currentSystem)
        pinned=$(nix eval --raw ".#legacyPackages.$system.zfs-dedup.src.rev")
        upstream=$(git ls-remote https://github.com/Mic92/zfs-dedup.git HEAD | cut -f1)
        if [[ "$pinned" = "$upstream" ]]; then
          echo "zfs-dedup is already at $pinned"
          exit 0
        fi
      fi
      package=by-name/zf/zfs-dedup/package.nix
      backup=$(mktemp)
      cp "$package" "$backup"
      trap 'mv "$backup" "$package"' EXIT
      ${
        lib.escapeShellArgs (nix-update-script {
          extraArgs = [ "--version=branch" ];
        })
      } "$@"
      # Without release tags, nix-update uses 0 as the base version. Use the
      # newly pinned source's Cargo.toml version instead.
      source_path=$(nix-build . -A zfs-dedup.src --no-out-link)
      python3 - "$source_path" <<'PY'
      import pathlib
      import re
      import sys
      import tomllib

      source = pathlib.Path(sys.argv[1])
      base = tomllib.loads((source / "Cargo.toml").read_text())["package"]["version"]
      package = pathlib.Path("by-name/zf/zfs-dedup/package.nix")
      text = package.read_text()
      text = re.sub(r'(?m)^  version = "0-unstable-', lambda _: f'  version = "{base}-unstable-', text)
      package.write_text(text)
      PY
      trap - EXIT
      rm "$backup"
    '';
  };

  meta = {
    description = "Offline block-level deduplication for ZFS using block cloning";
    homepage = "https://github.com/Mic92/zfs-dedup";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "zfs-dedup";
  };
}
