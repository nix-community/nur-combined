{
  fetchFromGitHub,
  gitUpdater,
  gpodder,
  libhandy,
}:

let
  self = gpodder.overridePythonAttrs (
    finalAttrs: prevAttrs: {
      pname = "gpodder-adaptive";
      version = "3.11.5+1";
      src = fetchFromGitHub {
        owner = "gpodder";
        repo = "gpodder";
        rev = "adaptive/${finalAttrs.version}";
        hash = "sha256-LLrgRGQB6F3AioUsgHWYBUinGQppfFdipK1rfxbsuAs=";
      };

      # nixpkgs `gpodder` uses the `format = "other"` Makefile build flow.
      # upstream specifies a Makefile, and it's just `setup.py` calls plus a few other deps.
      # however, it calls the build Python, which breaks for cross compilation.
      # nixpkgs knows how to cross-compile setuptools formats, so use that and only mimic the
      # parts of the Makefile that aren't part of that.
      # TODO: upstream this into main nixpkgs `gpodder` package.
      format = "setuptools";
      # XXX(2026-01-13): silence a buggy nixpkgs assertion: `assert (getFinalPassthru "pyproject" != null) -> (format == null)`
      pyproject = null;
      preBuild = ''
        make \
          "PREFIX=$out" \
          "share/applications/gpodder-url-handler.desktop" \
          "share/applications/gpodder.desktop" \
          "share/dbus-1/services/org.gpodder.service"
      '';

      buildInputs = prevAttrs.buildInputs ++ [
        libhandy
      ];

      # nixpkgs would expect `pname` to match the name specified in src, but i'm intentionally naming
      # the package "gpodder-adaptive" instead of "gpodder"
      dontCheckPythonMetadata = true;

      passthru.updateScript = gitUpdater {
        rev-prefix = "adaptive/";
      };
    }
  );
in
self
// {
  meta = self.meta // {
    # ensure nix thinks the canonical position of this derivation is inside my own repo,
    # not upstream nixpkgs repo. this ensures that the updateScript can patch the version/hash
    # of the right file. meta.position gets overwritten if set in overrideAttrs, hence this
    # manual `//` hack
    position =
      let
        pos = builtins.unsafeGetAttrPos "src" self;
      in
      "${pos.file}:${toString pos.line}";
  };
}
