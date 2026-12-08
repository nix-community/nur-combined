{ lib, writeShellApplication, python3, hdx }:
writeShellApplication {
  name = "fetch-deveco";
  runtimeInputs = [ python3 ];
  text = ''
    export HDX_FALLBACK=${lib.getExe hdx}
    exec python3 ${./fetch_deveco.py} "$@"
  '';
}
