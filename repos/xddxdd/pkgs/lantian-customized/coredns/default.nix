{
  lib,
  coredns,
  buildGoModule,
  installShellFiles,
  ...
}:
buildGoModule (finalAttrs: {
  inherit (coredns) pname version src;
  __structuredAttrs = true;
  strictDeps = true;

  patches = [ ./fix-large-axfr.patch ];

  nativeBuildInputs = [ installShellFiles ];

  vendorHash = "sha256-yE6nnObtW98yj+uH/WQ+ELJh6L4oqBrTvnBloM3fsXw=";

  # Override the go-modules fetcher derivation to fetch plugins
  modBuildPhase = ''
    cat > plugin.cfg <<EOF
    # Official plugins (trimmed)
    root:root
    metadata:metadata
    geoip:geoip
    cancel:cancel
    tls:tls
    proxyproto:proxyproto
    quic:quic
    grpc_server:grpc_server
    https:https
    https3:https3
    timeouts:timeouts
    multisocket:multisocket
    reload:reload
    nsid:nsid
    bufsize:bufsize
    bind:bind
    prometheus:metrics
    errors:errors
    log:log
    local:local
    any:any
    loadbalance:loadbalance
    acl:acl
    cache:cache
    dnssec:dnssec
    minimal:minimal
    transfer:transfer
    loop:loop
    forward:forward
    grpc:grpc

    # Custom plugins
    alias:github.com/serverwentdown/alias
    meshname:github.com/zhoreeq/coredns-meshname
    meship:github.com/zhoreeq/coredns-meship
    dn42:github.com/xddxdd/coredns-dn42
    EOF

    go get github.com/serverwentdown/alias@${"1.0.6"}
    go get github.com/zhoreeq/coredns-meshname@${"a3eb6c946497242b3d5aa73e979a62444299dde2"}
    go get github.com/zhoreeq/coredns-meship@${"ba2685d1803672262638f752edb0ae97932b58fa"}
    go get github.com/xddxdd/coredns-dn42@${"a7d54e43e9ab47951117d4a54615ecd3a45eda0f"}

    go mod vendor
    CC= GOOS= GOARCH= go generate
    go mod vendor
    go mod tidy

    mv -t vendor go.mod go.sum plugin.cfg
  '';

  preBuild = ''
    chmod -R u+w vendor
    mv -t . vendor/go.{mod,sum} vendor/plugin.cfg

    CC= GOOS= GOARCH= go generate
  '';

  doCheck = false;

  passthru.updateScript = [ (toString ./update.sh) ];
  meta = {
    maintainers = with lib.maintainers; [ xddxdd ];
    homepage = "https://github.com/xddxdd/coredns";
    description = "CoreDNS with Lan Tian's modifications";
    license = lib.licenses.asl20;
    mainProgram = "coredns";
  };
})
