# ChatGPT for Linux

Packages OpenAI's official Linux desktop preview, including Codex, for
`aarch64-linux` and `x86_64-linux`. This is not a web wrapper or the separate
Codex CLI package. OpenAI does not officially support NixOS.

From the repository root:

```sh
NIXPKGS_ALLOW_UNFREE=1 nix run --impure .#chatgpt
```

For a NixOS or Home Manager installation, allow the unfree `chatgpt` package
and add this repository's `chatgpt` output to your package list. Installing
the package provides the `chatgpt` command, desktop entry, icon, and upstream
file and `codex://` URL associations.

The app uses XWayland by default. Native Wayland is experimental upstream;
launch with `chatgpt --ozone-platform=wayland` to opt in. Linux computer use
is not yet supported by OpenAI. The package does not disable Chromium's sandbox.

## Runtime and cache

The launcher uses an app-scoped FHS environment to provide conventional Linux
library and executable paths, including for tools downloaded after installation.
It does not require host-wide `nix-ld` configuration or modify the vendor archive.
This environment is for compatibility, not a security boundary: ChatGPT retains
access to your files and network. The host must permit unprivileged user namespaces.
On Ubuntu, AppArmor may require a local policy allowing the Nix-store launcher;
do not work around this by passing `--no-sandbox` to ChatGPT.

The launcher copies approximately 45 MiB of bundled plugins into
`${XDG_CACHE_HOME:-$HOME/.cache}/chatgpt-nix/`, keyed by the immutable package path.
It makes this copy writable because ChatGPT edits plugin manifests after copying
them. Large unchanged resources remain symlinks to the Nix store. A lock and an
atomic rename protect initialization when multiple launches happen together.
Old package copies are retained for rollbacks; after closing ChatGPT, you can
remove unused copies or the entire `chatgpt-nix` cache. The launcher recreates it.
This cache is separate from your projects, chats, and installed plugin state.

OpenAI separately downloads and updates its workspace tools under
`$HOME/.cache/codex-runtimes`. These downloads are upstream application behavior
and are not pinned by this Nix package. They run inside the same FHS environment.
Python uses Nix's CA certificate bundle unless you supply `SSL_CERT_FILE`.

## Updates

`source.json` pins versioned official Debian downloads and their SHA-256 hashes.
Run `python3 pkgs/chatgpt/update.py` from the repository root with Python 3 and
curl available, or use the package's `passthru.updateScript`. The updater reads
OpenAI's HTTPS package indexes, verifies changed downloads, and refuses mismatched
architecture versions, downgrades, and unexpected package metadata.

The package is [updated daily](updates.md), and each new version is checked on
both architectures. The smoke test covers concurrent launches, cache permissions
and reuse, and GUI startup with the bundled Codex process under Xvfb. Chromium's
sandbox stays enabled.

If the app defers plugin setup because it does not know which features are
available yet, the smoke test reports that step as skipped. It does so only after
the full wait, and only if the app never started the setup. Test login and
account-dependent features by hand.
