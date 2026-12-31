# Carbium Nix packages

A [NUR](https://github.com/nix-community/NUR) repository with one package: `carbium`, the command line for Carbium's
Solana RPC, DAS, WebSocket, quote and webhook services.

Get a free key at [carbium.sh](https://carbium.sh). [API docs](https://carbium.sh/docs) | [SDKs and tools](https://carbium.sh/sdk) | [Plans](https://carbium.sh/pricing.md)

## Use

Run it once from the flake:

```sh
nix --extra-experimental-features 'nix-command flakes' run github:carbium-sh/nur-packages -- --help
```

Or build it without flakes:

```sh
nix-build https://github.com/carbium-sh/nur-packages/archive/main.tar.gz -A carbium
./result/bin/carbium --version
```

Quotes, prices and a few RPC reads work without a key, at 30 calls a minute per IP address. For the rest, set your
service key in `CARBIUM_KEY` or sign in with `carbium login`.

## What it installs

The [carbium](https://www.npmjs.com/package/carbium) package from npm and the packages it needs, each checked against
its hash in `pkgs/carbium/package-lock.json`, and run on the Node.js of your nixpkgs. It is tested on x86_64-linux,
aarch64-linux and aarch64-darwin. The notice about newer versions is off, because Nix does the updating.

The command line builds unsigned transactions. It holds no private key and signs nothing. Carbon Stream is not in this
package, because its gRPC client is a native addon.

## Updates

The `update` workflow runs daily, or by hand with a version. It takes the version npm calls latest, runs
`scripts/bump.sh`, builds and runs the package on the three platforms, and commits to `main` only when all of them pass.
GitHub turns a schedule off after 60 days without a commit; it is turned on again on the repository's Actions page.

## Licence

MIT
