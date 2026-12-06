{
  lib,
  fetchFromGitHub,
  buildGoModule,
}:
let
  rev = "fbac0b069f49445fd90f9fddb3e78f796f32bd9c";
in
buildGoModule rec {
  pname = "mihomo-smart";
  version = "0-unstable-${builtins.substring 0 7 rev}";

  src = fetchFromGitHub {
    owner = "vernesong";
    repo = "mihomo";
    inherit rev;
    hash = "sha256-u4bCxHOGTDeH2gowN3Yinqp3bnvIDWssNHIx5qW5wgg=";
  };
  vendorHash = "sha256-0BWG3YiLOHpEv3LjbxiM9xzNPdZSHGta1Yn7/JfgXAU=";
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
