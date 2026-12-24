{
  autoPatchelfHook,
  fetchFromGitHub,
  fetchurl,
  lib,
  llvmPackages_23,
  makeBinaryWrapper,
  nix-update-script,
  stdenvNoCC,
}:

let
  inherit (stdenvNoCC.hostPlatform) isLinux;
  inherit (llvmPackages_23) clang lld;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "blood";
  version = "0.0.22";

  # the compiler is written in Blood, so building it from source needs a release binary anyway
  src =
    let
      sources = {
        x86_64-linux = fetchurl {
          url = "https://github.com/anomalyco/blood/releases/download/v${finalAttrs.version}/blood-${finalAttrs.version}-linux-x86_64.tar.gz";
          hash = "sha256-8hiUUldZZ/ANdU6KnGfcapFfnY6BELZVFNz1JUfiC3s=";
        };
        aarch64-linux = fetchurl {
          url = "https://github.com/anomalyco/blood/releases/download/v${finalAttrs.version}/blood-${finalAttrs.version}-linux-arm64.tar.gz";
          hash = "sha256-KkART/E3CX6jkQNR+IWXYnEq9WfV1Dh8z5LtFQcdpGg=";
        };
        aarch64-darwin = fetchurl {
          url = "https://github.com/anomalyco/blood/releases/download/v${finalAttrs.version}/blood-${finalAttrs.version}-macos-arm64.tar.gz";
          hash = "sha256-wlmQ7/F4ffChvgSmYXP19Gwy0MnJB2bsOyinDW8X1cQ=";
        };
      };
    in
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "unsupported system: ${stdenvNoCC.hostPlatform.system}");

  sourceRoot = ".";

  nativeBuildInputs = [
    makeBinaryWrapper
  ]
  ++ lib.optional isLinux autoPatchelfHook;

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  # the executables are patched in postInstall, and can't change after std-store is sealed
  dontAutoPatchelf = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/libexec/blood
    cp -r blood blood-dev share std-store $out/libexec/blood
    install -Dm444 -t $out/share/licenses/blood LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt

    runHook postInstall
  '';

  # std-store is sealed to the exact bytes of the compiler, which patching changes,
  # so the patched compiler has to build its own
  postInstall =
    lib.optionalString isLinux ''
      autoPatchelf --no-recurse $out/libexec/blood

      rm -r $out/libexec/blood/std-store
      mkdir "$TMPDIR/std"
      cp -r ${finalAttrs.passthru.stdSrc}/std "$TMPDIR/std/std"
      echo 'Workspace { members: ["std"] }' > "$TMPDIR/std/workspace.blood"
      (
        cd "$TMPDIR/std"
        HOME="$TMPDIR" BLOOD_CC=${lib.getExe clang} PATH="$PATH:${lib.getBin lld}/bin" \
          $out/libexec/blood/blood build --std-store $out/libexec/blood/std-store
      )
    ''
    # GNU ld fails to link debug builds; darwin uses the clang and ld of Xcode
    + ''
      for bin in blood blood-dev; do
        makeWrapper $out/libexec/blood/$bin $out/bin/$bin ${lib.optionalString isLinux "--set-default BLOOD_CC ${lib.getExe clang}"} \
          --suffix PATH : ${lib.getBin lld}/bin
      done
    '';

  doInstallCheck = isLinux && stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform;
  installCheckPhase = ''
    runHook preInstallCheck

    (
      export HOME="$TMPDIR/home"
      mkdir "$HOME"
      cd "$HOME"

      $out/bin/blood --version | grep -F "blood ${finalAttrs.version} "
      $out/bin/blood new hello
      cd hello
      $out/bin/blood check
      $out/bin/blood test
      $out/bin/blood run | grep -F "hello from hello"
      $out/bin/blood build --release -o hello
      ./hello | grep -F "hello from hello"
    )

    runHook postInstallCheck
  '';

  passthru = {
    # the release archives don't include the source of the standard library
    stdSrc = fetchFromGitHub {
      owner = "anomalyco";
      repo = "blood";
      tag = "v${finalAttrs.version}";
      hash = "sha256-cKTClYp7lGg7g7yUDybvZFtJP488VRgGp9hx7z3NXhI=";
    };

    updateScript = nix-update-script {
      extraArgs = [
        "--commit"
        "--custom-dep"
        "stdSrc"
        finalAttrs.pname
      ];
    };
  };

  meta = {
    description = "Fast systems programming language that compiles to native code and WebAssembly";
    homepage = "https://github.com/anomalyco/blood";
    changelog = "https://github.com/anomalyco/blood/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "blood";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
