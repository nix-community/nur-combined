{
  lib,
  sing-box,

  # buildInputs
  cronet-go-beta,
}:

(sing-box.override { cronet-go = cronet-go-beta; }).overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "1.15.0-beta.3";
  __structuredAttrs = true;

  src = previousAttrs.src.override {
    hash = "sha256-WMhLW6MRLsaavlMCaVJIQXWC3lgRW7sxUCL+5nvQgsw=";
  };

  postPatch = ''
    grep -Fxq '// AAA Certificate Services' common/certificate/mozilla.go
    grep -Fq '// CN=emSign ECC Root CA - G3;' common/certificate/chrome.go

    sed -i -E \
      '/^\/\/ (CN=)?(AAA Certificate Services|emSign ECC Root CA - G3)(;|$)/,/^-----END CERTIFICATE-----$/d' \
      common/certificate/{mozilla,chrome}.go
  '';

  vendorHash = "sha256-Qn3HBJzpIri1cOHCQPQyZwAwGSIPUUKD+1uCThErI34=";

  tags = previousAttrs.tags ++ [
    "with_ikev2"
    "with_sstp"
  ];

  postInstall =
    lib.replaceString
      "install -Dm444 release/config/sing-box.rules $out/share/polkit-1/rules.d/sing-box.rules"
      ""
      previousAttrs.postInstall;
})
