{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  nix-update-script,
}:

stdenv.mkDerivation {
  pname = "w2c2";
  version = "0-unstable-2026-12-09";

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "turbolent";
    repo = "w2c2";
    rev = "b0df88f5f877aed16eae32b1699c55cd0b4d2027";
    hash = "sha256-s3xdjKQScIgP5LNYl0J8tvlT72uNNiHizv2G9sWdiac=";
  };

  nativeBuildInputs = [ cmake ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  doCheck = true;

  # TODO pr the wasi install upstream
  postInstall = ''
    install -Dm644 -t $out/lib wasi/libw2c2wasi.a
    install -Dm644 -t $out/include/wasi/ $src/wasi/*.h
  '';

  meta = {
    description = "Translates WebAssembly modules to portable C";
    homepage = "https://github.com/turbolent/w2c2";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "w2c2";
    platforms = lib.platforms.all;
  };
}
