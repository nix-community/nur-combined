{ lib, buildGoModule, fetchFromGitHub }:

buildGoModule rec {
  pname = "unirate-cli";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "UniRate-API";
    repo = "unirate-cli";
    rev = "v${version}";
    hash = "sha256-6N36/wWtgYTux4HYy4TIbyK3i3Fv64cdyWNYIKXAyEg=";
  };

  vendorHash = "sha256-stlQRNnKAL9lUsoF9DGgMVAIQbisNmeRlZm2mRuyCcc=";

  ldflags = [ "-s" "-w" "-X main.version=${version}" ];

  postInstall = ''
    mv $out/bin/unirate-cli $out/bin/unirate
  '';

  meta = {
    description = "Command-line client for the UniRate currency exchange rate API";
    longDescription = ''
      unirate converts amounts between currencies, prints current exchange
      rates and lists supported currencies using the UniRate API. Set
      UNIRATE_API_KEY to a free key from https://unirateapi.com.
    '';
    homepage = "https://unirateapi.com";
    changelog = "https://github.com/UniRate-API/unirate-cli/releases/tag/v${version}";
    license = lib.licenses.mit;
    mainProgram = "unirate";
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
}
