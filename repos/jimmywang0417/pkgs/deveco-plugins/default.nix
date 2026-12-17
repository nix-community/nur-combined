{
  lib,
  stdenv,
  stdenvNoCC,
  requireFile,
  fetchurl,
  python3,
  libarchive,
  autoPatchelfHook,
  nodejs_24,
  pname,
}:
let
  pin = (lib.importJSON ../deveco-studio/versions.json).${pname};
  code = pname == "deveco-code-plugin";
  root = if code then "deveco-code-plugin" else "ascf-support-plugin";
  pluginDir = "share/deveco-studio/plugins/${root}";
  # Use the exact optional dependency declared in the plugin's package.json.
  binding = fetchurl {
    url = "https://registry.npmjs.org/@lancedb/lancedb-linux-x64-gnu/-/lancedb-linux-x64-gnu-${pin.lancedb.version}.tgz";
    inherit (pin.lancedb) hash;
  };
in
stdenvNoCC.mkDerivation {
  inherit pname;
  inherit (pin) version;
  src = requireFile {
    inherit (pin) name hash;
    hashMode = "flat";
    message = ''
      Download ${pin.name} from https://developer.huawei.com/consumer/cn/download/
      and verify Huawei's SHA-256. Then run nix store add --mode flat ${pin.name}.
    '';
  };

  nativeBuildInputs = [ python3 libarchive ] ++ lib.optionals code [ autoPatchelfHook nodejs_24 ];
  buildInputs = lib.optional code stdenv.cc.cc.lib;
  dontUnpack = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchShebangs = true;
  installPhase = ''
    runHook preInstall
    native=$(python3 ${../../scripts/deveco_plugins.py} "$pname" "$version" "$src")
    share="$out/share/deveco-studio"
    mkdir -p "$share/plugins" "$share/archives"
    ln -s "$src" "$share/archives/${pin.name}"
    bsdtar -xf "$src" -C "$share/plugins"
    chmod -R u+rwX,go+rX "$share/plugins"
  '' + lib.optionalString code ''
    test "$native" = "${pin.lancedb.version}"
    modules="$out/${pluginDir}/lancedb_server/node_modules/@lancedb"
    mkdir "$modules/lancedb-linux-x64-gnu"
    bsdtar -xf ${binding} -C "$modules/lancedb-linux-x64-gnu" --strip-components 1
  '' + ''
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test -d "$out/${pluginDir}/lib"
    test ! -e "$out/bin"
    test -f "$out/share/deveco-studio/archives/${pin.name}"
  '' + lib.optionalString code ''
    export HOME="$TMPDIR/check-home"
    mkdir -p "$HOME"
    cd "$out/${pluginDir}/lancedb_server"
    node --input-type=module <<'JS'
    import assert from "node:assert/strict";
    import { connect } from "@lancedb/lancedb";
    const db = await connect(process.env.HOME + "/index");
    const table = await db.createTable("symbols", [
      { id: 1, vector: [1, 0] }, { id: 2, vector: [0, 1] }
    ]);
    const rows = await table.vectorSearch([0.1, 0.98]).limit(1).toArray();
    assert.equal(rows[0].id, 2);
    JS
  '' + ''
    runHook postInstallCheck
  '';

  passthru = { inherit pluginDir; };
  meta = {
    description = if code then "DevEco Studio CodeGenie plugin with Linux LanceDB support"
                  else "DevEco Studio ASCF plugin for HarmonyOS atomic services";
    homepage = "https://developer.huawei.com/consumer/cn/download/";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ] ++ lib.optional code lib.sourceTypes.binaryNativeCode;
  };
}
