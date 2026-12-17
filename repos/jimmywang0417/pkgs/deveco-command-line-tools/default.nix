{
  lib, stdenv, stdenvNoCC, callPackage, libarchive, makeWrapper, autoPatchelfHook,
  bash, coreutils, which, gnused, gnugrep, gawk, findutils, glibc, procps, python312,
  nodejs_24, pnpm_10_latest, jdk21_headless, src, version,
}:
let
  common = { inherit src version; };
  sdk = callPackage ./sdk.nix common;
  hdc = callPackage ./hdc.nix common;
  emulator = callPackage ./emulator.nix common;
  upstream = callPackage ../deveco-studio/linux.nix { };
  # restool invokes locale and Hvigor checks daemon ownership with ps.
  path = lib.makeBinPath [ bash coreutils which gnused gnugrep gawk findutils glibc procps ];
in
stdenvNoCC.mkDerivation {
  pname = "deveco-command-line-tools";
  inherit src version;
  outputs = [ "out" "extras" ];
  nativeBuildInputs = [ libarchive makeWrapper autoPatchelfHook python312 ];
  buildInputs = [ bash stdenv.cc.cc.lib ];
  dontUnpack = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;
  dontPatchShebangs = true;
  installPhase = ''
    runHook preInstall
    clt="$out/opt/command-line-tools"
    # Nix profiles merge both outputs recursively. The SDK and Node links
    # in extras must live outside the main output's directory.
    extra="$extras/opt/command-line-tools-extras"
    mkdir -p "$clt" "$extra" "$out/bin" "$extras/bin"
    bsdtar -xf "$src" -C "$clt" --strip-components 1 \
      --exclude 'command-line-tools/sdk' --exclude 'command-line-tools/emulator' \
      --exclude 'command-line-tools/tool' --exclude 'command-line-tools/appanalyzer/python'
    chmod -R u+rwX,go+rX "$clt"
    grep -Fx "# Version: $version" "$clt/version.txt"
    ${python312}/bin/python3 "${upstream}/scripts/patch-previewer.py" \
      "$clt/hvigor/hvigor-ohos-plugin/node_modules/@ohos/coverage/lib/src/commandLine/localTest/previewer.js"

    # DevEco CLI verifies the canonical paths of the entry points. Keep real
    # launchers inside the CLT root while sharing the SDK and Linux binaries.
    tools=default/openharmony/toolchains
    mkdir -p "$clt/sdk/$tools" "$clt/tool/node/bin" "$clt/emulator"
    for part in default default/openharmony "$tools"; do
      for entry in "${sdk}/share/sdk/$part/"*; do
        dest="$clt/sdk/$part/$(basename "$entry")"
        [[ -e "$dest" || "$dest" == "$clt/sdk/$tools/hdc" ]] || ln -s "$entry" "$dest"
      done
    done
    makeWrapper ${hdc}/bin/hdc "$clt/sdk/$tools/hdc"
    ln -s ${hdc}/bin/hdc "$out/bin/hdc"
    makeWrapper ${emulator}/bin/hemulator "$clt/emulator/Emulator"
    ln -s Emulator "$clt/emulator/Emulator.exe"
    ln -s ${jdk21_headless} "$clt/tool/jre"
    # Hvigor uses dirname(process.execPath)/npm. A symlink or wrapper
    # resolves to nixpkgs' slim Node output, which has no adjacent npm.
    cp -L ${nodejs_24}/bin/node "$clt/tool/node/bin/node"
    ln -s ${nodejs_24}/lib "$clt/tool/node/lib"
    ln -s lib/node_modules "$clt/tool/node/node_modules"
    for tool in npm npx corepack; do
      if [[ -x "${nodejs_24}/bin/$tool" ]]; then
        ln -s "${nodejs_24}/bin/$tool" "$clt/tool/node/bin/$tool"
      fi
    done
    for program in "$clt"/tool/node/bin/*; do
      ln -s "bin/$(basename "$program")" "$clt/tool/node/"
    done

    # Hvigor normally bootstraps pnpm with npm on the first project sync.
    # Use the patched nixpkgs release for both the wrapper and the engine.
    pnpmRoot="$clt/tool/pnpm"
    mkdir -p "$pnpmRoot/node_modules/.bin"
    ln -s ${pnpm_10_latest}/libexec/pnpm "$pnpmRoot/node_modules/pnpm"
    ln -s ${pnpm_10_latest}/bin/pnpm "$pnpmRoot/node_modules/.bin/pnpm"
    substituteInPlace "$clt/hvigor/bin/hvigorw.js" \
      --replace-fail 'o.default.resolve(e.HVIGOR_USER_HOME, "wrapper", "tools", e.PNPM_VERSION)' "\"$pnpmRoot\"" \
      --replace-fail 'd.resolve(b, "wrapper", "tools", p.PNPM_VERSION)' 'p.HVIGOR_WRAPPER_TOOLS_HOME'
    substituteInPlace "$clt/hvigor/hvigor/src/common/const/path-const.js" \
      --replace-fail 'path_1.default.resolve(exports.HVIGOR_USER_HOME,"wrapper","tools",exports.PNPM_VERSION)' "\"$pnpmRoot\""

    # Keep auxiliary commands out of the default profile. The executable bit
    # and the position of the shebang vary between vendor scripts.
    mkdir "$extra/bin"
    mv "$clt"/{apicompat,appanalyzer,arktsdoc,codescanner} "$extra/"
    mv "$clt"/bin/{api-compat,appanalyzer,arktsdoc,codescanner} "$extra/bin/"
    ln -s ${python312} "$extra/appanalyzer/python"
    ln -s "$clt/tool" "$clt/sdk" "$extra/"
    for dir in "$clt" "$extra"; do
      chmod +x "$dir"/bin/* "$dir"/*/bin/*
      patchShebangs --host "$dir"/bin "$dir"/*/bin
    done
    sed -i '1i#!${lib.getExe bash}' "$clt/hstack/bin/hstack"
    # Standard clients may omit initializationOptions. Preserve explicitly
    # supplied project and SDK paths, including paths containing spaces.
    substituteInPlace "$clt/arkts-lsp/lib/out/index.js" \
      --replace-fail '.initializationOptions.clientType' '.initializationOptions?.clientType'
    substituteInPlace "$clt/arkts-lsp/bin/arkts-lsp" \
      --replace-fail $'PASSTHROUGH=\n' $'PASSTHROUGH=()\n' \
      --replace-fail 'PASSTHROUGH="$PASSTHROUGH $1"' 'PASSTHROUGH+=("$1")' \
      --replace-fail '"$INDEX_PATH" --stdio $PASSTHROUGH' \
      '"$INDEX_PATH" --stdio "''${PASSTHROUGH[@]}" "--projectPath=$PWD" "--sdkPath=$DEVECO_SDK_HOME"'
    for tool in ohpm hvigorw hstack codelinter arkts-lsp arktsdoc api-compat codescanner appanalyzer; do
      if [[ -f "$clt/bin/$tool" ]]; then
        dir="$clt"
        dest="$out"
      else
        dir="$extra"
        dest="$extras"
      fi
      makeWrapper "$dir/bin/$tool" "$dest/bin/$tool" \
        --set DEVECO_SDK_HOME "$clt/sdk" --set HDC_HOME "$clt/sdk/$tools" \
        --set DEVECO_NODE_HOME "$clt/tool/node" --set NODE_HOME "$clt/tool/node" \
        --set JAVA_HOME "$clt/tool/jre" \
        --prefix PATH : "$clt/tool/node/bin:$clt/tool/jre/bin:$out/bin" \
        --suffix PATH : "${path}"
    done
    ln -s codelinter "$out/bin/hcodelinter"
    ln -s arktsdoc "$extras/bin/harktsdoc"
    runHook postInstall
  '';
  postFixup = ''
    autoPatchelf "$clt/arkts-lsp/lib/node_modules/better-sqlite3/build/Release" \
      "$clt/codelinter/linter/performanceAgent" "$extra/codescanner/cpp-agent" \
      "$clt/ohpm/node_modules/@ohos/tar_rs/@ohos/tar_rs.linux-x64-gnu.node" \
      "$clt/hvigor/hvigor-ohos-plugin/node_modules/oxc-resolver/resolver.linux-x64-gnu.node"
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    for tool in node npm pnpm java clang diff; do
      test ! -e "$out/bin/$tool" && test ! -e "$extras/bin/$tool" || exit 1
    done
    "$out/bin/hdc" -v
    "$out/bin/ohpm" -v
    "$out/bin/hvigorw" --version
    "$out/bin/codelinter" -v
    "$out/bin/hstack" --version
    "$clt/tool/node/bin/node" -e '
      const npm = require("node:path").join(require("node:path").dirname(process.execPath), "npm")
      require("node:child_process").execFileSync(npm, ["--version"])
      require.resolve("pnpm", { paths: [process.argv[1]] })
    ' "$pnpmRoot"
    test "$("$pnpmRoot/node_modules/.bin/pnpm" --version)" = "${pnpm_10_latest.version}"
    "$clt/tool/node/bin/node" -e 'require(process.argv[1])' \
      "$clt/arkts-lsp/lib/node_modules/better-sqlite3/build/Release/better_sqlite3.node"
    for tool in arktsdoc api-compat codescanner appanalyzer; do
      test -x "$extras/bin/$tool"
    done
    runHook postInstallCheck
  '';
  passthru = {
    inherit sdk hdc emulator;
    runtimePath = path;
  };
  meta = {
    description = "Huawei Command Line Tools for HarmonyOS development";
    homepage = "https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-commandline-get";
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "hvigorw";
    outputsToInstall = [ "out" ];
  };
}
