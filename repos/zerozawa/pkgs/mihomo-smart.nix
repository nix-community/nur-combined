{
  lib,
  fetchFromGitHub,
  buildGoModule,
}:
let
  rev = "d7c67333617e162f698a1339bb0b7fc9aa7547d6";
in
buildGoModule rec {
  pname = "mihomo-smart";
  version = "0-unstable-${builtins.substring 0 7 rev}";

  src = fetchFromGitHub {
    owner = "vernesong";
    repo = "mihomo";
    inherit rev;
    hash = "sha256-MdGTZ+uQ5Y8e/DBEQ/I9MoC4/hT5Qy6hjgeMoDcc7DE=";
  };
  vendorHash = "sha256-zvHuyl4NWeZNZhkRxRKTNNCFkVQit02i5B44H66caN8=";
  excludedPackages = [ "./test" ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/metacubex/mihomo/constant.Version=${version}"
  ];

  tags = [
    "with_gvisor"
  ];

  # network required
  doCheck = false;

  postInstall = ''
    mv $out/bin/mihomo $out/bin/mihomo-smart
  '';

  meta = with lib; {
    description = "Another Mihomo Kernel.";
    homepage = "https://github.com/vernesong/mihomo";
    license = licenses.gpl3Only;
    mainProgram = pname;
    platforms = platforms.all;
    sourceProvenance = with sourceTypes; [ fromSource ];
  };
}
