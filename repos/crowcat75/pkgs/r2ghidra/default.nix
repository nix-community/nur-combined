{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  python3,
  git,
  radare2,
  zlib,
}:

let
  ghidraNativeSrc = fetchFromGitHub {
    owner = "radareorg";
    repo = "ghidra-native";
    rev = "c958826f04a63f76c1e2eb517c3a1bbca9045656";
    hash = "sha256-/ubxU2uWUr1brql4K9ydS4z1aH4AJyJw2y7cAPFXczE=";
  };
in
stdenv.mkDerivation {
  pname = "r2ghidra";
  version = "6.2.6";

  src = fetchFromGitHub {
    owner = "radareorg";
    repo = "r2ghidra";
    rev = "5f5e607bb9cfc8aefbb7a0f21735263716379fec";
    hash = "sha256-ttdU6oHihazZb+RL2cRsWZ2T470O6ECdU7CsZQXAH8g=";
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    python3
    git
    radare2
  ];

  buildInputs = [
    radare2
    zlib
  ];

  postPatch = ''
    # Supply the Meson subproject before the offline build.
    cp -r ${ghidraNativeSrc} subprojects/ghidra-native
    chmod -R u+w subprojects/ghidra-native

    # Install plugins under this output, independent of the radare2 prefix.
    substituteInPlace meson.build \
      --replace-fail \
        "r2_plugdir = res.stdout().strip()" \
        "r2_plugdir = get_option('prefix') / 'lib/radare2/${radare2.version}'" \
      --replace-fail \
        "r2_plugdir = prefix + '/lib/radare2/plugins'" \
        "r2_plugdir = prefix / 'lib/radare2/${radare2.version}'"

    # Only ship SLEIGH definitions for analyzing x86 and x86-64.
    printf 'x86\n' > ghidra-processors.txt.default
  '';

  enableParallelBuilding = false;
  strictDeps = true;

  postInstall = ''
    pluginDir="$out/lib/radare2/${radare2.version}"

    test -f "$pluginDir/libcore_r2ghidra.so"
    test -d "$pluginDir/r2ghidra_sleigh"
    test -f "$pluginDir/r2ghidra_sleigh/x86.ldefs"
    test -f "$pluginDir/r2ghidra_sleigh/x86.sla"
    licenses="$out/share/licenses/r2ghidra"
    install -Dm644 -t "$licenses" "$src"/{LICENSE.md,LESSER.md,COPYING}
    install -Dm644 ${ghidraNativeSrc}/LICENSE "$licenses/ghidra-native.txt"
  '';

  meta = {
    description = "Native Ghidra decompiler plugin for radare2";
    homepage = "https://github.com/radareorg/r2ghidra";
    license = with lib.licenses; [
      lgpl3Only
      asl20
    ];
    platforms = [ "x86_64-linux" ];
  };
}
