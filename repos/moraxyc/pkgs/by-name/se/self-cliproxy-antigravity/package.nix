{
  lib,
  stdenv,
  buildGoModule,
  runtimeShell,

  sources,
  source ? sources.self-cliproxy-antigravity,
}:
let
  inherit (stdenv.hostPlatform.go) GOOS GOARCH;
  library = "cliproxy-antigravity${stdenv.hostPlatform.extensions.sharedLibrary}";
in
buildGoModule (finalAttrs: {
  inherit (source)
    pname
    version
    src
    vendorHash
    ;

  proxyVendor = true;

  postPatch = ''
    substituteInPlace internal/agy/login.go internal/agy/login_test.go internal/plugin/plugin_test.go \
      --replace-fail '#!/bin/sh' '#!${runtimeShell}'
  '';

  env.CGO_ENABLED = "1";

  # go install -buildmode=c-shared refuses main packages outside GOPATH without -o
  buildPhase = ''
    runHook preBuild

    go build -buildvcs=false -buildmode=c-shared \
      -ldflags "-s -w -X github.com/adeebahmad01/cliproxy-antigravity/internal/config.Version=${finalAttrs.version}" \
      -o ${library} ./cmd/plugin

    CGO_ENABLED=0 go build -buildvcs=false -trimpath -ldflags "-s -w"       -o cliproxy-antigravity-mcp ./cmd/mcp-helper

    runHook postBuild
  '';

  checkPhase = ''
    runHook preCheck

    export HOME="$(mktemp -d)"
    export XDG_CONFIG_HOME="$HOME"
    export GOFLAGS=''${GOFLAGS//-trimpath/}
    go vet ./...
    go test ${
      lib.optionalString (stdenv.hostPlatform.isx86_64 || stdenv.hostPlatform.isAarch64) "-race "
    }-v ./...

    $CC -O2 -Wall -Wextra -Werror scripts/abi_smoke.c -o abi_smoke ${lib.optionalString stdenv.hostPlatform.isLinux "-ldl"}
    EXPECTED_PLUGIN_VERSION=${lib.escapeShellArg finalAttrs.version} \
      ./abi_smoke ./${library}

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    target="$out/lib/cliproxyapi/plugins/${GOOS}/${GOARCH}"
    install -Dm755 ${library} "$target/${library}"
    install -Dm644 cliproxy-antigravity.h "$out/include/cliproxy-antigravity.h"

    install -Dm755 cliproxy-antigravity-mcp "$out/bin/cliproxy-antigravity-mcp"

    runHook postInstall
  '';

  meta = {
    description = "Antigravity CLI provider plugin for CLIProxyAPI (Moraxyc fork)";
    homepage = "https://github.com/Moraxyc/cliproxy-antigravity";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ moraxyc ];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
