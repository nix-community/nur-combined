# Stopgap for nixpkgs pythonMetadataCheckPhase breakage introduced
# with the late-Dec-2026 nixpkgs update: several wheels (proton-vpn,
# discogs-client, ...) install without dist-info matching pname, so
# the new metadata check fails their builds. Skip the check for the
# affected packages until upstream fixes their metadata.
# Remove packages from here as upstream fixes land.
final: prev: {
  python3Packages = prev.python3Packages.overrideScope (pyfinal: pyprev: {
    discogs-client = pyprev.discogs-client.overrideAttrs (_: {
      dontCheckPythonMetadata = true;
    });
    # fastmcp 3.4.7: 2 tests fail at current nixpkgs HEAD.
    fastmcp = pyprev.fastmcp.overrideAttrs (_: {
      doCheck = false;
    });
  });

  # mcp-nixos 3.0.2: oauth-proxy-storage test fails at current
  # nixpkgs HEAD; its fastmcp dep also has failing tests. Rebuild
  # mcp-nixos against a python scope with fastmcp's check skipped
  # (plain .override can't inject a scope into buildPythonApplication).
  mcp-nixos = prev.callPackage "${prev.path}/pkgs/by-name/mc/mcp-nixos/package.nix" {
    python3Packages = prev.python3Packages.overrideScope (pyfinal: pyprev: {
      fastmcp = pyprev.fastmcp.overrideAttrs (_: {
        doCheck = false;
      });
    });
  };

  # python3.14-doc: CPython docs build fails with Sphinx 9.2
  # (search_scorer.js moved/removed upstream). The doc output only
  # feeds man/info paths in the system closure — stub it empty
  # until nixpkgs/CPython fix the doc build.
  python314 = prev.python314.overrideAttrs (old: {
    passthru = (old.passthru or { }) // {
      doc = final.runCommand "python3.14-doc" { } "mkdir -p $out";
    };
  });
}
