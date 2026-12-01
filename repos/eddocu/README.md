# Eddocu for Nix

[Eddocu](https://eddocu.com) edits PDF, Word and PowerPoint documents, offline included. This repository holds only
the Nix expression that installs the official Linux release from eddocu.com; it contains no Eddocu source code.

Eddocu is **proprietary** (unfree): allow it with `nixpkgs.config.allowUnfree = true;` or an
`allowUnfreePredicate` that names `eddocu`. x86_64 Linux only.

## Install

With flakes:

```sh
NIXPKGS_ALLOW_UNFREE=1 nix run --impure github:yeargun/nur-packages#eddocu    # try it
nix profile install github:yeargun/nur-packages#eddocu                        # install
```

From [NUR](https://github.com/nix-community/NUR), once it is listed there:

```nix
environment.systemPackages = [ pkgs.nur.repos.eddocu.eddocu ];
```

Without flakes:

```sh
NIXPKGS_ALLOW_UNFREE=1 nix-env -f https://github.com/yeargun/nur-packages/archive/main.tar.gz -iA eddocu
```

The app doesn't update itself when installed through Nix; a new release updates this expression.

## License

Eddocu is proprietary software: <https://eddocu.com/terms>. The Nix expressions in this repository (and nothing
else) are available under the MIT license, so distributions may reuse them; see [LICENSE](LICENSE).

Problems with the package: open an issue here. Problems with the app: support@eddocu.com.
