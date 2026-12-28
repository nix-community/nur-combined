{
  lib,
  sing-box,

  # buildInputs
  cronet-go-beta,
}:

(sing-box.override { cronet-go = cronet-go-beta; }).overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "1.15.0-beta.7";
  __structuredAttrs = true;

  src = previousAttrs.src.override {
    hash = "sha256-K5PWDrN845BWNgpkOM5adPvnraOAjLHTvDvY1Fgds4o=";
  };

  postPatch = ''
    grep -Fxq '// AAA Certificate Services' common/certificate/mozilla.go
    grep -Fq '// CN=emSign ECC Root CA - G3;' common/certificate/chrome.go

    sed -i -E \
      '/^\/\/ (CN=)?(AAA Certificate Services|emSign ECC Root CA - G3)(;|$)/,/^-----END CERTIFICATE-----$/d' \
      common/certificate/{mozilla,chrome}.go
  '';

  vendorHash = "sha256-BWZnW5RvgWmIo2SMJ5B2RNGZjsuxCLChi/Cy5oFwLlU=";

  tags = [
    "with_quic"
    "with_dhcp"
    "with_wireguard"
    "with_utls"
    "with_acme"
    "with_clash_api"
    "with_tailscale"
    "with_netbird"
    "with_cloudflared"
    "with_naive_outbound"
    "with_usbip"
    "with_openvpn"
    "with_openconnect"
    "with_ikev2"
    "with_sstp"
    "badlinkname"
    "tfogo_checklinkname0"
  ];

  postInstall =
    lib.replaceString
      "install -Dm444 release/config/sing-box.rules $out/share/polkit-1/rules.d/sing-box.rules"
      ""
      previousAttrs.postInstall;
})
