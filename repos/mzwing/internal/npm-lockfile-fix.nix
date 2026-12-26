# Fix npm lockfiles before prefetching dependencies.
final: prev: let
  inherit (final.lib) getExe;

  # Upstream v0.1.1 left 0.1.0 in setup.py, failing pythonMetadataCheckPhase until NixOS/nixpkgs#607248 lands
  npm-lockfile-fix = prev.npm-lockfile-fix.overrideAttrs (old: {
    postPatch =
      (old.postPatch or "")
      + "\n"
      + ''
        if [[ -f setup.py ]] && grep -qF 'version="0.1.0"' setup.py; then
          substituteInPlace setup.py \
            --replace-fail 'version="0.1.0"' "version=\"$version\""
        fi
      '';
  });

  fetchNpmDeps = args:
    (prev.fetchNpmDeps args).overrideAttrs (old: {
      # Run after lockfile patches.
      preBuild =
        (old.preBuild or "")
        + ''
          if [[ -f npm-shrinkwrap.json ]]; then
            npm_lockfile=npm-shrinkwrap.json
          elif [[ -f package-lock.json ]]; then
            npm_lockfile=package-lock.json
          else
            npm_lockfile=
          fi

          # Skip complete lockfiles.
          if [[ -n "$npm_lockfile" ]] && ${getExe final.jq} -e '
            any(
              (.packages // {} | to_entries[]);
              (.key | contains("node_modules/"))
                and (.value | has("resolved") | not)
            )
          ' "$npm_lockfile" >/dev/null; then
            echo "Repairing missing npm lockfile metadata in $npm_lockfile"
            ${getExe final.npm-lockfile-fix} -r "$npm_lockfile"
          fi
        '';

      # Configure requests without changing fetchNpmDeps SSL settings.
      env =
        (old.env or {})
        // {
          REQUESTS_CA_BUNDLE = "${final.cacert}/etc/ssl/certs/ca-bundle.crt";
        };
    });
in {
  inherit fetchNpmDeps npm-lockfile-fix;

  # Use the wrapped fetcher.
  buildNpmPackage = prev.buildNpmPackage.override {inherit fetchNpmDeps;};
}
