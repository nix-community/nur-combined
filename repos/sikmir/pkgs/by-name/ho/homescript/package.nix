{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule {
  pname = "homescript";
  version = "0-unstable-2026-12-07";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "homescript-dev";
    repo = "server";
    rev = "9559aade51b98c7f78e67e1e71f89ec9206950d8";
    hash = "sha256-dkjaRDz7RJsTSvKgnZWXOYvfC1xLLceuENvblCx4dhU=";
  };

  vendorHash = "sha256-g15Sx/nLm8trGr3JDD0/xJEzJ/abmhb1HyawjyWoV6M=";

  subPackages = [ "cmd/server" ];

  postInstall = ''
    mv $out/bin/{,homescript-}server
  '';

  meta = {
    description = "Homescript Server";
    homepage = "https://github.com/homescript-dev/server";
    license = lib.licenses.free;
    maintainers = [ lib.maintainers.sikmir ];
    platforms = lib.platforms.unix;
  };
}
