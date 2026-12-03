{
  lib,
  buildGoModule,
  fetchFromGitHub,
  go_1_26,
  stdenv,
  chromium,
  makeWrapper,
}:

let
  buildGoModuleWithGo126 = buildGoModule.override { go = go_1_26; };
in
buildGoModuleWithGo126 (
  {
    pname = "anubis-fetch";
    version = "0.1.0-unstable-2026-10-01";

    src = fetchFromGitHub {
      owner = "fzakaria";
      repo = "anubis-fetch";
      rev = "8e7197dd6fc5fe9cd3af5111048d394b7bcb3468";
      hash = "sha256-y79LWCnsRworq1DIu3FpKxYRICvKcRS2gNLGeOhDuDo=";
    };

    vendorHash = "sha256-FnV7lp6mBVWgJ/m5SeSKOvzngFX5FN7UKbaoFUvrrE4=";
    subPackages = [ "." ];
    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ makeWrapper ];

    postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
      wrapProgram $out/bin/anubis-fetch \
        --set CHROMIUM_BIN ${chromium}/bin/chromium
    '';

    ldflags = [
      "-s"
      "-w"
    ];

    meta = {
      description = "Fetch URLs from behind Anubis' proof-of-work and Cloudflare's fingerprint walls";
      homepage = "https://github.com/fzakaria/anubis-fetch";
      license = lib.licenses.mit;
      mainProgram = "anubis-fetch";
    };
  }
  // lib.optionalAttrs (lib.hasSuffix "-darwin" stdenv.hostPlatform.system) {
    __darwinAllowLocalNetworking = true;
  }
)
