{ lib
, stdenvNoCC
, fetchzip
}:

let
  version = "0.11.1";

  # Kept up to date by scripts/update.sh
  hashes = {
    "x86_64-linux" = "sha256-gzn6gfp1Z/4PdRV66124rQL13pHBys5ac+RRXJhwQHs=";
    "x86_64-darwin" = "sha256-OjYgCGIz+TxRl5Q+QyNO8RBHZoci7WCuaPdbadTsYGs=";
    "x86_64-windows" = "sha256-A8iPBQDFD9svxr1EqvblJOjmLMI0wuJr4rI0sNlq8Co=";
  };

  assets = {
    "x86_64-linux" = { suffix = "Linux_x64.tar.gz"; exe = "deflix-stremio"; };
    "x86_64-darwin" = { suffix = "macOS_x64.tar.gz"; exe = "deflix-stremio"; };
    "x86_64-windows" = { suffix = "Windows_x64.zip"; exe = "deflix-stremio.exe"; };
  };

  sys = stdenvNoCC.hostPlatform.system;

  a = assets.${sys} or (throw
    "deflix-stremio: no prebuilt asset for system '${sys}' (supported: ${lib.concatStringsSep ", " (lib.attrNames assets)})");
in
  stdenvNoCC.mkDerivation {
    pname = "deflix-stremio";
    inherit version;

    src = fetchzip {
      url       = "https://github.com/doingodswork/deflix-stremio/releases/download/v${version}/deflix-stremio_v${version}_${a.suffix}";
      hash      = hashes.${sys};
      stripRoot = false; 
    };

    dontBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin"

      exe="$(find "$src" -maxdepth 2 -type f -name '${a.exe}' -print -quit)"
      if [ -z "$exe" ]; then
      echo "ERROR: could not find ${a.exe} in $src" >&2
      echo "Contents:" >&2
      find "$src" -maxdepth 2 -type f >&2
      exit 1
      fi

      install -Dm0755 "$exe" "$out/bin/${a.exe}"
      runHook postInstall
    '';

    meta = with lib; {
      description = "Deflix addon for Stremio (prebuilt binary)";
      homepage    = "https://github.com/doingodswork/deflix-stremio";
      license     = licenses.agpl3Only;
      maintainers =
        let m = lib.maintainers or {};
        in lib.optionals (m ? szanko) [ m.szanko ];
      mainProgram = "deflix-stremio";
      sourceProvenance = [ sourceTypes.binaryNativeCode ];
      platforms   = [ "x86_64-linux" "x86_64-darwin" "x86_64-windows" ];
    };
  }

