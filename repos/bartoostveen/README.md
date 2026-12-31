# nix-packages

Bart's packages for the Nix package manager that can't/won't get upstreamed.

**Contents:**

* [Usage](#usage)
  * [Using fetchers](#using-fetchers)
  * [Using flakes](#using-flakes)
    * [Using packages directly](#using-packages-directly)
      * [flake-parts](#flake-parts)
      * [Generic flakes](#generic-flakes)
    * [Using overlays](#using-overlays)
  * [Configuration](#configuration)
* [Binary cache](#binary-cache)
  * [Usage](#usage)
  * [More information](#more-information)
  * [Disclaimer](#disclaimer)
* [Package search](#package-search)
* [License](#license)

## Usage

### Using fetchers

```nix
import (pkgs.fetchFromForgejo {
  domain = "git.bartoostveen.nl";
  owner = "bart";
  repo = "nix-packages";
  rev = "<insert revision here>";
  hash = ""; # rebuild, then copy-paste actual hash
}) { inherit pkgs; }
```

### Using flakes

#### Using packages directly

##### `flake-parts`

```nix
inputs = {
  bart-packages = {
    url = "git+https://git.bartoostveen.nl/bart/nix-packages.git";
    inputs.nixpkgs.follows = "nixpkgs";
  };
};

perSystem = { inputs', ... }: {
  my.attribute.here = inputs'.bart-packages.packages;
};
```

##### Generic flakes

```nix
{
  inputs = {
    bart-packages = {
      url = "git+https://git.bartoostveen.nl/bart/nix-packages.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ ... }: {
    my.attribute.here = inputs.bart.packages.${system}.packages;
  };
}
```

#### Using overlays

```nix
import inputs.nixpkgs {
  overlays = [
    inputs.bart-packages.overlays.default
  ];
}
```

### Configuration

You may configure this package set through overlays:

```nix
import inputs.nixpkgs {
  overlays = [
    (_: _: {
      _bartPackages = {
        suppressSystemWarning = true;
        prefix = "bart";
      };
    })
    # Optional: if packages not yet imported otherwise
    inputs.bart-packages.overlays.default
  ]
}
```

> [!TIP]
> There is `inputs.bart-packages.overlays.suppressSystemWarning` for convenience as well.

> [!NOTE]
> `prefix` means the attribute name the package set lives at when importing them. E.g. setting it to `"foo"` makes these packages available at `pkgs.foo`, keeping it `null` makes these packages available as an overlay, possibly replacing other packages.

## Binary cache

> [!NOTE]
> This binary cache is currently experimental and only provides `x86_64-linux`
> packages, with a few small exceptions, use at your own discretion if you
> trust me.

There is a binary cache at `cache.bartoostveen.nl`. You can find the public key
below. When (if ever) the public key gets rotated, it'll be noted here.

### Usage

<details open>
<summary>Using flakes</summary>

Add this to `flake.nix`:

```nix
{
  nixConfig = {
    extra-substituters = [
      "https://cache.bartoostveen.nl"
    ];
    extra-trusted-public-keys = [
      "cache.bartoostveen.nl-1:0gPERwddB9HV6CKUyojCw1693lVH2I4oWrxC/ntIlGU="
    ];
  };
}
```

</details>

<details>
<summary>nix.conf</summary>

Add this to `nix.conf`:

```text
substituters = http://127.0.0.1:48720 https://cache.nixos.org/
trusted-public-keys = cache.bartoostveen.nl-1:0gPERwddB9HV6CKUyojCw1693lVH2I4oWrxC/ntIlGU=
```

</details>

### More information

The binary cache holds binaries built on [my personal Hydra instance](https://hydra.bartoostveen.nl/jobset/pkgs/unstable).

I only guarantee that binaries for packages contained in the last evaluation on
Hydra are available, though there might be binaries for packages of many more
evaluations depending on how recent the last garbage collect was, for example.

In the future, I will have release branches (for convenience, no testing
guarantees) so the latest commit on the release branch always points to the
point in time Hydra has managed to build up to.

### Disclaimer

There are no availability or testing guarantees. Refer to this project's
license for the legally binding terms.

## Package search

You may make use of [my NüschtOS Search instance](https://search.boostveen.nl/packages?scope=bart-packages) to find packages (<https://search.boostveen.nl/packages?scope=bart-packages>, [unstable](https://test.search.boostveen.nl/packages?scope=bart-packages)). This index is updated regularly, at least once a week.

## License

This package repository is licensed under the [MIT license](./LICENSE).
