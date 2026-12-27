{
  lib,
  stdenv,
  gtksourceview3,
  rocqPackages,
}:

# nixpkgs' vsrocq-language-server fails to build on Darwin because its
# gtksourceview 3.24.11 dependency does not compile with newer clang:
# incompatible pointer types are an error by default. nixpkgs only passes
# the workaround flag to GCC, so rebuild the affected dependency chain with
# the flag added for clang too. On other platforms, use the original package.
let
  original = rocqPackages.vsrocq-language-server;
in
if stdenv.hostPlatform.isDarwin then
  let
    gtksourceview3-fixed = gtksourceview3.overrideAttrs (old: {
      env = (old.env or { }) // {
        NIX_CFLAGS_COMPILE =
          ((old.env or { }).NIX_CFLAGS_COMPILE or "") + " -Wno-error=incompatible-pointer-types";
      };
    });

    ocamlPackages = rocqPackages.rocq-core.ocamlPackages;

    lablgtk3-sourceview3 = ocamlPackages.lablgtk3-sourceview3.overrideAttrs (old: {
      buildInputs = map (dep: if lib.getName dep == "gtksourceview" then gtksourceview3-fixed else dep) (
        old.buildInputs or [ ]
      );
    });
  in
  original.overrideAttrs (old: {
    pname = "vsrocq-language-server-patched";

    buildInputs = map (
      dep: if lib.getName dep == "lablgtk3-sourceview3" then lablgtk3-sourceview3 else dep
    ) (old.buildInputs or [ ]);

    meta = (old.meta or { }) // {
      description = "Language server for the vsrocq vscode/codium extension (clang-compatible build)";
    };
  })
else
  original
