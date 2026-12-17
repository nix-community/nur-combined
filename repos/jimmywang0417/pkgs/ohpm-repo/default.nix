{
  lib,
  stdenvNoCC,
  bash,
  coreutils,
  jq,
  libarchive,
  nodejs_24,
  requireFile,
  unzip,
}:
let
  release = (builtins.fromJSON (builtins.readFile ../deveco-studio/versions.json)).ohpm-repo;
in
stdenvNoCC.mkDerivation {
  pname = "ohpm-repo";
  inherit (release) version;
  src = requireFile {
    inherit (release) name hash;
    hashMode = "flat";
    message = ''
      Download ${release.name} from https://developer.huawei.com/consumer/cn/download/ohpm-repo
      and verify Huawei's SHA-256 before running
      nix-store --add-fixed sha256 ${release.name}
    '';
  };

  nativeBuildInputs = [ jq unzip ];
  dontUnpack = true;
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    app="$out/libexec/ohpm-repo"
    mkdir -p "$app" "$out/bin"
    unzip -q "$src" -d "$app"
    test -f "$app/bin/repo.js"
    test -f "$app/conf/config.yaml"
    # The download includes a build number after the CLI version.
    jq -e --arg version "''${version%.*}" '
      .name == "@ohos/ohpm-repo" and .version == $version
    ' "$app/package.json"

    # Upstream install/deploy runs sed on ~/.bashrc or ~/.zshrc, then asks
    # the user to source it. Record just the path for subsequent invocations.
    config="$app/libs/packages/config/config.js"
    grep -q 'exports.setEnvironmentVariable=function' "$config"
    chmod u+w "$config"
    cat >> "$config" <<'JS'

    exports.setEnvironmentVariable = (name, value) => {
      if (name !== 'OHPM_REPO_DEPLOY_ROOT' || !require('node:path').isAbsolute(value)) {
        throw new Error('Expected an absolute ohpm-repo deployment root')
      }
      require('node:fs').writeFileSync(process.env.HOME + '/deploy-root', value, { mode: 0o600 })
      require('log4js').shutdown(() => process.exit(0))
    }
    JS

    substitute ${./launcher.sh} "$out/bin/ohpm-repo" \
      --replace-fail '@shell@' '${lib.getExe bash}' \
      --replace-fail '@path@' '${lib.makeBinPath [ nodejs_24 coreutils libarchive ]}' \
      --replace-fail '@app@' "$app"
    chmod +x "$out/bin/ohpm-repo"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/check-home"
    export XDG_DATA_HOME="$HOME/data" XDG_CONFIG_HOME="$HOME/config"
    mkdir -p "$HOME"
    "$out/bin/ohpm-repo" -v | grep -F "''${version%.*}"
    # Init the local file database as the Nix build user. Never start a server.
    timeout 60 "$out/bin/ohpm-repo" install
    test -s "$XDG_CONFIG_HOME/ohpm-repo/config.yaml"
    dir=$(cat "$XDG_DATA_HOME/ohpm-repo/deploy-root")
    test "$dir" = "$XDG_DATA_HOME/ohpm-repo/ohpm-repo"
    test -s "$dir/conf/config.yaml"
    test ! -e "$HOME/.bashrc"
    test ! -e "$HOME/.zshrc"
    runHook postInstallCheck
  '';

  meta = {
    description = "Huawei private package registry for HarmonyOS";
    homepage = "https://developer.huawei.com/consumer/cn/doc/HarmonyOS-guides/ide-ohpm-repo-quickstart/";
    license = lib.licenses.unfree;
    mainProgram = "ohpm-repo";
    platforms = [ "x86_64-linux" ];
  };
}
