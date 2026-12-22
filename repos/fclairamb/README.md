# nur-packages

[NUR](https://github.com/nix-community/NUR) repository of [SolidPing](https://github.com/solidping).

![Build and populate cache](https://github.com/solidping/nur-packages/workflows/Build%20and%20populate%20cache/badge.svg)

## Packages

| Package | Description |
|---|---|
| `solidping` | [SolidPing](https://github.com/solidping/solidping), self-hosted uptime and synthetic monitoring. Prebuilt release binaries for x86_64-linux, aarch64-linux, riscv64-linux, x86_64-darwin and aarch64-darwin. |
| `solidping-client` | `sp`, the SolidPing CLI: manage and monitor SolidPing instances. Prebuilt release binaries for the same platforms. |

Both packages always share one version.

## Usage

Without NUR set up:

```console
$ nix-build https://github.com/solidping/nur-packages/archive/main.tar.gz -A solidping
$ ./result/bin/solidping serve
```

With flakes:

```console
$ nix run github:solidping/nur-packages#solidping -- serve
$ nix profile install github:solidping/nur-packages#solidping-client
```

Once the repository is in NUR:

```console
$ nix-shell -p nur.repos.solidping.solidping
```

Only the CLI:

```console
$ nix-env -f https://github.com/solidping/nur-packages/archive/main.tar.gz -iA solidping-client
$ sp --version
```

SolidPing listens on port 4000 and stores its data in SQLite by default. See the [documentation](https://docs.solidping.io).

## Updating

`pkgs/solidping/sources.json` holds the version and the hashes of both packages. Regenerate it from a release's checksum files (needs `curl`, `jq`, `xxd`):

```console
$ pkgs/solidping/update.sh          # latest release
$ pkgs/solidping/update.sh 0.62.0   # a given release
```

## License

The Nix expressions in this repository are MIT licensed. SolidPing itself is AGPL-3.0.
