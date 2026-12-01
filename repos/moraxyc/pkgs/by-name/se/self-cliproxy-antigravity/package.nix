{
  cliproxy-antigravity,
  runtimeShell,

  sources,
  source ? sources.self-cliproxy-antigravity,
}:
cliproxy-antigravity.overrideAttrs (
  _finalAttrs: prevAttrs: {
    inherit (source)
      pname
      version
      src
      vendorHash
      ;

    postPatch = ''
      substituteInPlace login.go login_test.go scripts/abi_smoke.py \
        --replace-fail '#!/bin/sh' '#!${runtimeShell}'
    '';

    meta = prevAttrs.meta // {
      description = "${prevAttrs.meta.description} (Moraxyc fork)";
      homepage = "https://github.com/Moraxyc/cliproxy-antigravity";
    };
  }
)
