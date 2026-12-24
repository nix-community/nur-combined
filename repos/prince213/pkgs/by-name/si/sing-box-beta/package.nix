{
  lib,
  sing-box,

  # buildInputs
  cronet-go-beta,
}:

(sing-box.override { cronet-go = cronet-go-beta; }).overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "1.15.0-beta.6";
  __structuredAttrs = true;

  src = previousAttrs.src.override {
    hash = "sha256-Ip5U1YA9iCdkSCNmJDlhc6LooNEf0C2hUcZ+Wi4S5Po=";
  };

  postPatch = ''
    grep -Fxq '// AAA Certificate Services' common/certificate/mozilla.go
    grep -Fq '// CN=emSign ECC Root CA - G3;' common/certificate/chrome.go

    sed -i -E \
      '/^\/\/ (CN=)?(AAA Certificate Services|emSign ECC Root CA - G3)(;|$)/,/^-----END CERTIFICATE-----$/d' \
      common/certificate/{mozilla,chrome}.go
  '';

  vendorHash = "sha256-oKdWdaGDSC57JXlOAqc7kHuy/hK4239iKqJHIUpgq4s=";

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
