# Captive Portal Auto Login

Run a one-shot captive portal check:

```sh
nix run github:NicoWeio/nur-packages#captivePortalAutoLogin -- --oneshot
```

Omit `--oneshot` for continuous monitoring. NetworkManager connectivity
checking must be enabled. Nix supplies the Java runtime and `nmcli` via the
package wrapper; no global Java installation is required.

The package builds the Linux JAR from the upstream release with Gradle 9
and skips Android targets.
Upstream has no explicit license, so the package is marked unfree.
Do not redistribute the build output through a public binary cache without
permission.

After changing the upstream release, record dependencies with both the flake's
locked Gradle and the current CI Gradle. Each version resolves its own Kotlin
DSL plugin. Run from the repository root and commit the merged manifest.

```sh
manifest=captive-portal-auto-login/gradle-deps.json
locked_manifest=$(mktemp)

updater=$(nix build --no-link --print-out-paths .#captivePortalAutoLogin.updateDeps)
"$updater"
cp "$manifest" "$locked_manifest"

updater=$(nix build --no-link --print-out-paths --no-write-lock-file \
  --override-input nixpkgs github:NixOS/nixpkgs/nixos-unstable \
  .#captivePortalAutoLogin.updateDeps)
"$updater"

jq -sS --indent 1 '.[0] * .[1]' "$locked_manifest" "$manifest" > "$manifest.tmp"
mv "$manifest.tmp" "$manifest"
rm "$locked_manifest"
```
