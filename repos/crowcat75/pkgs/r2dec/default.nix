{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  radare2,
}:

let
  quickjsSrc = fetchFromGitHub {
    owner = "quickjs-ng";
    repo = "quickjs";
    rev = "v0.8.0";
    hash = "sha256-o0Cpy+20EqNdNENaYlasJcKIGU7W4RYBcTMsQwFTUNc=";
  };
in
stdenv.mkDerivation {
  pname = "r2dec";
  version = "unstable-2026-08-16";

  src = fetchFromGitHub {
    owner = "wargio";
    repo = "r2dec-js";
    rev = "32ada0dc8bffd1e3ec55d6134531eaae244502ed";
    hash = "sha256-SQN1zmRyIxxSKpkZWIV1+5Iv4T2oR9DhgxhNvA4rSZ8=";
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
  ];

  buildInputs = [
    radare2
  ];

  # Supply the Meson subproject before the offline build.
  postPatch = ''
    cp -r ${quickjsSrc} subprojects/libquickjs
    chmod -R u+w subprojects/libquickjs

    cp -r subprojects/packagefiles/libquickjs/. \
      subprojects/libquickjs/
  '';

  mesonFlags = [
    "-Dstandalone=false"
    "-Dr2_incdir=${radare2}/include/libr"
    "-Dr2_libdir=${radare2}/lib"
    "-Dr2_plugdir=lib/radare2/${radare2.version}"
  ];

  # Limit peak memory while compiling QuickJS.
  enableParallelBuilding = false;

  strictDeps = true;

  postInstall = ''
    test -f "$out/lib/radare2/${radare2.version}/libcore_pdd.so"
    licenses="$out/share/licenses/r2dec"
    install -Dm644 -t "$licenses" "$src"/LICENSES/*.txt
    install -Dm644 ${quickjsSrc}/LICENSE "$licenses/QuickJS-NG.txt"
    grep -rh 'SPDX-FileCopyrightText:' "$src/c" "$src/js" | sort -u > "$licenses/AUTHORS"
    test -s "$licenses/AUTHORS"
  '';

  meta = {
    description = "JavaScript-based decompiler plugin for radare2";
    homepage = "https://github.com/wargio/r2dec-js";
    license = with lib.licenses; [
      bsd3
      mit
    ];
    platforms = [ "x86_64-linux" ];
  };
}
