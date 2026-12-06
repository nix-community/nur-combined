{
  # keep-sorted start
  fetchFromTangled,
  stdenv,
  zig_0_16,
  # keep-sorted end
}:
stdenv.mkDerivation {
  pname = "usage-core";
  version = "0.1.0";

  # ptr.pet/provide-usage, at the revision the upstream albedo flake pins.
  src = fetchFromTangled {
    did = "did:plc:2lf7buutfnfcucljnmaypf7u";
    rev = "3951be35ff0309ca6fc53253af556406a9553b15";
    hash = "sha256-IugYHRlY/Vq7cKtHXwwxW/PoThNUaCEl5ypKv1ZGgoc=";
  };

  # Match the compiler version declared by build.zig.zon.
  nativeBuildInputs = [zig_0_16];

  # The build.zig ranlib step hardcodes zig-out, so the default prefix it is
  # (no --prefix): artifacts are copied out in installPhase instead. build.zig
  # defaults to a Debug build for the host CPU, so optimise fully and target the
  # baseline CPU to keep cached binaries portable.
  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR/home"
    zig build --cache-dir "$TMPDIR/zig-cache" --global-cache-dir "$TMPDIR/zig-global-cache" -Doptimize=ReleaseFast -Dcpu=baseline

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin
    cp zig-out/bin/usage $out/bin/usage

    runHook postInstall
  '';
}
