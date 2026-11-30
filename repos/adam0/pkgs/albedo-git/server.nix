{
  # keep-sorted start
  bash,
  beam29Packages,
  chrome-headless-shell,
  coreutils,
  fetchFromGitHub,
  fetchgit,
  fetchurl,
  gleam,
  lib,
  makeWrapper,
  openssh,
  python314,
  render,
  rustPlatform,
  src,
  stdenv,
  usageCore,
  # keep-sorted end
}: let
  inherit
    (beam29Packages)
    # keep-sorted start
    erlang
    pc
    rebar3WithPlugins
    # keep-sorted end
    ;
  inherit
    (builtins)
    # keep-sorted start
    readFile
    toFile
    # keep-sorted end
    ;
  inherit
    (lib)
    # keep-sorted start
    concatMapStrings
    concatMapStringsSep
    makeBinPath
    toLower
    versionAtLeast
    # keep-sorted end
    ;
  inherit (rustPlatform) fetchCargoVendor;

  # The sources are formatted by Gleam 1.19, whose formatter and 1.18's each
  # reject the other's output. Channels still shipping 1.18 build it from source.
  gleam19 =
    if versionAtLeast gleam.version "1.19.0"
    then gleam
    else
      gleam.overrideAttrs (finalAttrs: _: {
        version = "1.19.0";
        src = fetchFromGitHub {
          owner = "gleam-lang";
          repo = "gleam";
          tag = "v${finalAttrs.version}";
          hash = "sha256-uMD1ZI8A0gdQbIFvJ9q9CVSJ+jvxJiCzdJ1d2r/BHys=";
        };
        cargoDeps = fetchCargoVendor {
          inherit
            (finalAttrs)
            # keep-sorted start
            pname
            src
            version
            # keep-sorted end
            ;
          hash = "sha256-TZWaKlgdKKM7IUjYu96rbgWsNjHW16E+UKleB68yIh0=";
        };
        # nixpkgs runs the compiler's suite for this release already.
        doCheck = false;
      });

  # esqlite loads the pc plugin during its Rebar3 build, which cannot fetch
  # plugins from Hex inside the Nix sandbox.
  rebar3 = rebar3WithPlugins {plugins = [pc];};

  runtimePath = makeBinPath [
    # keep-sorted start
    bash
    chrome-headless-shell
    coreutils
    erlang
    python314
    render
    # keep-sorted end
  ];

  # Copy from the pinned source so restricted NUR evaluation needs no IFD.
  manifest = fromTOML (readFile ./apps/albedo/manifest.toml);

  gitHashes.barrel_mcp.dependencyHash = "sha256-ST03fWrxFciSqiREfoRHUDs5NqRTuF4Wfhduetsqe0w=";

  packages =
    map (p: {
      inherit (p) name version source;
      archive =
        if p.source == "hex"
        then
          fetchurl {
            url = "https://repo.hex.pm/tarballs/${p.name}-${p.version}.tar";
            sha256 = toLower p.outer_checksum;
          }
        else if p.source == "git"
        then
          fetchgit {
            url = p.repo;
            rev = p.commit;
            hash = gitHashes.${p.name}.dependencyHash;
          }
        else throw "Unsupported Gleam package source: ${p.source}";
    })
    (builtins.filter (p: p.source != "local") manifest.packages);

  packageIndex = toFile "packages.toml" (
    "[packages]\n"
    + concatMapStrings (p: "${p.name} = \"${p.version}\"\n") manifest.packages
    + "\n[git]\n"
    + concatMapStrings (p: "[git.${p.name}]\ncommit = \"${p.commit}\"\n")
    (builtins.filter (p: p.source == "git") manifest.packages)
  );
in
  stdenv.mkDerivation {
    pname = "albedo-server";
    version = "1.0.0";

    inherit src;
    # The daemon project lives in apps/albedo; its path dependencies resolve
    # against the rest of the source tree.
    sourceRoot = "${src.name}/apps/albedo";

    nativeBuildInputs = [
      # keep-sorted start
      erlang
      gleam19
      makeWrapper
      rebar3
      # keep-sorted end
    ];

    buildPhase = ''
      runHook preBuild

      # Updating src also requires refreshing the vendored dependency manifest.
      ${python314}/bin/python3 - <<'PY'
      import re
      import tomllib
      from pathlib import Path

      upstream = tomllib.loads(Path("manifest.toml").read_text())
      vendored = tomllib.loads(Path("${./apps/albedo/manifest.toml}").read_text())
      if upstream != vendored:
          raise SystemExit("Refresh pkgs/albedo-git/apps/albedo/manifest.toml from the pinned source")

      # Gleam leaves the requirements of path dependencies stale in the root
      # manifest when their gleam.toml changes, and compiles them in that
      # order, so take each local package's requirements from its gleam.toml.
      local = {
          p["name"]: sorted(tomllib.loads((Path(p["path"]) / "gleam.toml").read_text()).get("dependencies", {}))
          for p in upstream["packages"]
          if p["source"] == "local"
      }

      def requirements(match):
          line = match.group(0)
          name = re.search(r'name = "([^"]+)"', line).group(1)
          listed = ", ".join(f'"{r}"' for r in local[name])
          return re.sub(r"requirements = \[[^\]]*\]", f"requirements = [{listed}]", line)

      text = Path("manifest.toml").read_text()
      text = re.sub(r'^ *\{ name = .*source = "local".*$', requirements, text, flags=re.M)
      Path("manifest.toml").write_text(text)
      PY

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME" build/packages

      # priv/python links to the shared python/ tree; ship a copy.
      rm priv/python
      cp -R ../../python priv/python

      ${concatMapStringsSep "\n" (p: ''
          mkdir -p build/packages/${p.name} "$TMPDIR/hex-${p.name}"
          ${
            if p.source == "hex"
            then ''
              tar -xf ${p.archive} -C "$TMPDIR/hex-${p.name}"
              tar -xzf "$TMPDIR/hex-${p.name}/contents.tar.gz" -C build/packages/${p.name}
            ''
            else ''
              cp -R ${p.archive}/. build/packages/${p.name}/
            ''
          }
        '')
        packages}
      cp ${packageIndex} build/packages/packages.toml
      # Local dependencies remain in the source tree. A fresh fingerprint keeps
      # Gleam from resolving their versions over the network in the sandbox.
      ${concatMapStringsSep "\n" (p: "touch build/packages/${p.name}.config_fingerprint")
        (builtins.filter (p: p.source == "local") manifest.packages)}
      chmod -R u+w build/packages

      gleam export erlang-shipment

      runHook postBuild
    '';

    postInstall = import ./install-notices.nix {
      dependencyRoot = "build/packages";
      pname = "albedo-server";
      inherit src;
    };

    meta.license = import ./license.nix {inherit lib;};

    installPhase = ''
      runHook preInstall

      mkdir -p $out/lib/albedo $out/bin
      cp -R build/erlang-shipment/. $out/lib/albedo/

      # Kernels import this python from the read-only store, where Python
      # cannot cache bytecode, so each would compile it again (megabytes per
      # kernel). Hash-checked, because the store resets every mtime.
      ${python314}/bin/python3 -m compileall -q --invalidation-mode checked-hash $out/lib/albedo/albedo/priv/python

      mkdir -p $out/lib/albedo/albedo/priv/bin
      ln -s ${render}/bin/albedo-render $out/lib/albedo/albedo/priv/bin/albedo-render
      ln -s ${usageCore}/bin/usage $out/lib/albedo/albedo/priv/bin/usage

      makeWrapper $out/lib/albedo/albedo/priv/bin/albedo-daemon $out/bin/albedo-daemon --add-flags "$out/lib/albedo/entrypoint.sh run" --set-default ALBEDO_BUILD $out/bin/albedo-daemon --prefix PATH : ${runtimePath} --suffix PATH : ${makeBinPath [openssh]}

      runHook postInstall
    '';
  }
