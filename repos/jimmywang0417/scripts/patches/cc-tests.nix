# Only the offline settings and renderer tests, in the package build sandbox.
let
  f = builtins.getFlake (toString ../..);
  pkg = f.packages.x86_64-linux.cc-switch;
in
pkg.overrideAttrs (old: {
  pname = "cc-switch-patch-contract";
  buildPhase = ''
    pnpm exec vitest run tests/components/GeneralSection.trayStyle.test.tsx
    pnpm run build:renderer
    cargo test --release --locked --offline --manifest-path src-tauri/Cargo.toml --lib \
      linux_quick_panel_uses_the_package_default_and_keeps_a_saved_choice \
      -- --nocapture | tee persistence.log
    grep -F '1 passed' persistence.log
  '';
  installPhase = "mkdir -p $out; cp persistence.log $out/";
  dontFixup = true;
})
