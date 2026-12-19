{
  lib,
  buildGoModule,
  src,
  version,
  unpaxer,
  makeWrapper,
}:
buildGoModule {
  pname = "unpaxer-bridge";
  inherit version;
  inherit src;
  vendorHash = "sha256-i6pg+JATgxeYsed84P+QgIeks1NGuxtYYDCfy7aDVzc=";
  subPackages = [ "cmd/unpaxer-bridge" ];
  nativeBuildInputs = [ makeWrapper ];
  postFixup = ''
    wrapProgram "$out/bin/unpaxer-bridge" --prefix PATH : ${lib.makeBinPath [ unpaxer ]}
  '';
  meta = {
    description = "detection and extraction recipes for unpaxer";
    homepage = "https://github.com/Kris-Taileer/UNpaXer";
    license = lib.licenses.gpl3Plus;
    mainProgram = "unpaxer-bridge";
    platforms = unpaxer.meta.platforms;
  };
}
