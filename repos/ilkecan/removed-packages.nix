# Don't merge this into `packages.nix`. `overlay.nix` imports that file too, so
# an entry here would replace the nixpkgs package of the same name.
{
  keyguard = throw "`keyguard` has been removed because Nixpkgs already includes it. Replace `pkgs.nur.repos.ilkecan.keyguard` with `pkgs.keyguard`.";
  kunkun = throw "`kunkun` has been removed because upstream has abandoned version 0.1. It may be added back once version 2 is released.";
  scopebuddy = throw "`scopebuddy` has been removed because Nixpkgs has included it since version 26.11. Replace `pkgs.nur.repos.ilkecan.scopebuddy` with `pkgs.scopebuddy`.";
  wl-find-cursor = throw "`wl-find-cursor` has been removed because Nixpkgs has included it since version 26.11. Replace `pkgs.nur.repos.ilkecan.wl-find-cursor` with `pkgs.wl-find-cursor`.";
  zellij-autolock = throw "`zellij-autolock` has been removed because Nixpkgs has included it since version 26.11. Replace `\${pkgs.nur.repos.ilkecan.zellij-autolock}/share/zellij/plugins/zellij-autolock.wasm` with `\${pkgs.zellijPlugins.autolock}`.";
  zellij-workspace = throw "`zellij-workspace` has been removed because Nixpkgs has included it since version 26.11. Replace `\${pkgs.nur.repos.ilkecan.zellij-workspace}/share/zellij/plugins/zellij-workspace.wasm` with `\${pkgs.zellijPlugins.workspace}`.";
}
