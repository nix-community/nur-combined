{
  lib,
  caddy,
  fetchFromGitHub,
  stdenv,
}:
let
  # Keep the published Caddy plugin source, while updating its go-spiffe
  # dependency to the first release with ML-DSA SVID support.
  spiffeSource = stdenv.mkDerivation {
    pname = "caddy-realm-spiffe-source";
    version = "0.2.0-pq";
    src = fetchFromGitHub {
      owner = "oluceps";
      repo = "caddy-plugins-realm";
      rev = "1c56fe94286ea9e74452dabbc042d3035fc051c7";
      hash = "sha256-SHxMbE2ZMCjHcpLEb+IOzlZnLglWbYlzRGuRjdy7zMg=";
    };
    dontConfigure = true;
    dontBuild = true;
    postPatch = ''
      substituteInPlace spiffe/go.mod \
        --replace-fail 'github.com/spiffe/go-spiffe/v2 v2.6.0' 'github.com/spiffe/go-spiffe/v2 v2.10.0'
    '';
    installPhase = ''
      mkdir -p "$out"
      cp -a . "$out/"
    '';
  };
in
(caddy.withPlugins {
  plugins = [
    "github.com/caddy-dns/cloudflare@v0.0.0-20250724223520-f589a18c0f5d"
    "github.com/mholt/caddy-ratelimit@v0.1.0"
    "github.com/ss098/certmagic-s3@v0.0.0-20250607141218-0c4ff782fbd0"
    "github.com/greenpau/caddy-security@v1.1.31"
    "github.com/mholt/caddy-l4@v0.0.0-20260112235400-e24201789f06"
    "github.com/caddyserver/forwardproxy@v0.0.0-20260321230143-0aab84dad4fc"
    "github.com/oluceps/caddy-plugins-realm/spiffe@v0.2.0=${spiffeSource}/spiffe"
  ];
  hash = "sha256-CqXOevbEXgcKnD9PtKPehSEUGgLGi8cA5X3EvPczHVY=";
  doInstallCheck = false;
}).overrideAttrs
  (previous: {
    # xcaddy records a local module replacement in the generated go.mod. The
    # plugin source is already vendored before removing that build-only path.
    src = previous.src.overrideAttrs (source: {
      buildPhase = source.buildPhase + ''
        buildenv=$(echo buildenv*)
        sed -i -E '/^replace .* => \/nix\/store\//d; s# => /nix/store[^ ]*##g' \
          "$buildenv/go.mod" "$buildenv/vendor/modules.txt"
      '';
    });
    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      $out/bin/caddy list-modules | grep -Fx http.handlers.forward_proxy
      $out/bin/caddy list-modules | grep -Fx tls.get_certificate.spiffe
      $out/bin/caddy list-modules | grep -Fx tls.client_auth.verifier.spiffe
      runHook postInstallCheck
    '';
  })
