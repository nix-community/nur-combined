# https://github.com/NixOS/nixpkgs/pull/6789
{
  lib,
  pillow,
  qrcode,
  source,
}:
qrcode.overridePythonAttrs (_finalAttrs: prevAttrs: {
  version = lib.removePrefix "v" source.version;
  inherit (source) src;
  optional-dependencies.pil = [pillow];
  pythonImportsCheck = ["qrcode"];
  meta =
    (prevAttrs.meta or {})
    // {
      sourceProvenance = [lib.sourceTypes.fromSource];
    };
})
