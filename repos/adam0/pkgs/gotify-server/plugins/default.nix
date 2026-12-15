{
  # keep-sorted start
  buildGoModule,
  callPackage,
  go,
  gotify-server,
  lib,
  stdenvNoCC,
  # keep-sorted end
}: let
  inherit
    (builtins)
    # keep-sorted start
    mapAttrs
    readDir
    # keep-sorted end
    ;
  inherit
    (lib)
    # keep-sorted start
    filterAttrs
    pipe
    # keep-sorted end
    ;

  root = ./.;

  serverGoMod = "${gotify-server.src}/go.mod";

  mkGotifyPlugin = args @ {
    # keep-sorted start
    dependencyHash,
    meta ? {},
    pname,
    src,
    version,
    # keep-sorted end
    ...
  }: let
    # go.mod capped to the server's dependency versions; tidying fetches modules.
    # The server version in the name forces a rebuild, and a hash check, on server bumps.
    patchedSrc = stdenvNoCC.mkDerivation {
      name = "${pname}-${version}-gotify-server-${gotify-server.version}-patched-src";
      inherit src;

      nativeBuildInputs = [go];

      outputHashAlgo = "sha256";
      outputHashMode = "recursive";
      outputHash = dependencyHash;

      buildPhase = ''
        export HOME=$TMPDIR
        cp ${serverGoMod} server-go.mod

        go run github.com/gotify/plugin-api/cmd/gomod-cap@v1.0.0 -from server-go.mod -to go.mod

        serverGoVersion=$(awk '/^go / {print $2; exit}' server-go.mod)
        go mod edit -go="$serverGoVersion"

        serverToolchain=$(awk '/^toolchain / {print $2; exit}' server-go.mod)
        if [ -n "$serverToolchain" ]; then
          go mod edit -toolchain="$serverToolchain"
        fi

        rm server-go.mod
        go mod tidy
      '';

      installPhase = ''
        mkdir -p $out
        cp -r . $out/
      '';
    };
  in
    buildGoModule (
      (removeAttrs args [
        # keep-sorted start
        "dependencyHash"
        "meta"
        # keep-sorted end
      ])
      // {
        # pname, src, vendorHash and version come from args, so nix-update finds
        # them in the plugin's file; src stays the upstream fetcher it can follow.
        postPatch = ''
          cp ${patchedSrc}/go.mod ${patchedSrc}/go.sum .
        '';

        proxyVendor = true;

        # Same server-version key as patchedSrc, so a stale module cache cannot satisfy vendorHash.
        overrideModAttrs = _: {
          name = "${pname}-${version}-gotify-server-${gotify-server.version}-go-modules";
        };

        # keep-sorted start
        doCheck = false;
        env.CGO_ENABLED = 1;
        # keep-sorted end

        buildPhase = ''
          runHook preBuild
          go build -a -installsuffix cgo -ldflags "-w -s" -buildmode=plugin -o ${pname}.so .
          runHook postBuild
        '';

        installPhase = ''
          runHook preInstall
          install -Dm755 ${pname}.so $out/${pname}.so
          runHook postInstall
        '';

        meta =
          meta
          // {
            # keep-sorted start
            description = meta.description or "";
            license = meta.license or lib.licenses.unfree;
            platforms = meta.platforms or lib.platforms.linux;
            # keep-sorted end
          };
      }
    );

  call = name: callPackage (root + "/${name}") {inherit mkGotifyPlugin;};
in
  pipe root [
    readDir
    (filterAttrs (_: type: type == "directory"))
    (mapAttrs (name: _: call name))
  ]
  // {
    inherit mkGotifyPlugin;
  }
