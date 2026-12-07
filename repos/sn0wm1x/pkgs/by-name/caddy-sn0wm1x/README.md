# caddy-sn0wm1x

Caddy with plugins selected by SN0WM1X: forwardproxy, dns-cloudflare,
caddy-docker-proxy, caddy-l4, caddy-dynamicdns and caddy-webdav, plus the upstream
QUIC BBRv1 patch.

## Usage

```sh
nix run github:sn0wm1x/ur#caddy-sn0wm1x -- run --config ./Caddyfile
```

For Docker label discovery, grant access to the Docker API and run:

```sh
nix run github:sn0wm1x/ur#caddy-sn0wm1x -- docker-proxy --caddyfile-path ./Caddyfile
```

## NixOS

Add the flake input:

```nix
inputs.sn0wm1x.url = "github:sn0wm1x/ur";
inputs.sn0wm1x.inputs.nixpkgs.follows = "nixpkgs";
```

In your NixOS configuration, with `inputs` available through `specialArgs`:

```nix
services.caddy = {
  enable = true;
  package = inputs.sn0wm1x.packages.${pkgs.stdenv.hostPlatform.system}.caddy-sn0wm1x;
};
```

## Container image

The package also builds a container image that matches the upstream
[caddy-docker](https://github.com/caddyserver/caddy-docker) layout:

```sh
nix build .#caddy-sn0wm1x.image
docker load < result
```

`.github/workflows/image.yml` publishes it as `ghcr.io/sn0wm1x/caddy-sn0wm1x`
for `linux/amd64` and `linux/arm64`, tagged `latest`, the Caddy minor version
(for example `2.11`) and the exact version (for example `2.11.9`). The
per-architecture images stay available as `<version>-amd64` and
`<version>-arm64`.

Nix decides when a rebuild is needed. The workflow evaluates the image
derivation output path for each architecture and asks the `sn0wm1x` Cachix
cache whether that exact output already exists; only missing architectures are
built, and only then are the registry tags updated. Build jobs push their image
to the cache, so the cache records which images were already built and
published. If a run fails after building, for example during the registry push,
re-run it with `force` to republish:

```sh
gh workflow run image.yml --repo sn0wm1x/ur -f force=true
```

Serve your own Caddyfile:

```sh
docker run --rm \
  --publish 80:80 --publish 443:443 --publish 443:443/udp \
  --volume "$PWD/Caddyfile:/etc/caddy/Caddyfile:ro" \
  --volume caddy-data:/data \
  ghcr.io/sn0wm1x/caddy-sn0wm1x:latest
```

Or let caddy-docker-proxy discover sites from Docker labels:

```sh
docker run --rm \
  --publish 80:80 --publish 443:443 --publish 443:443/udp \
  --volume /var/run/docker.sock:/var/run/docker.sock \
  --volume caddy-data:/data \
  ghcr.io/sn0wm1x/caddy-sn0wm1x:latest docker-proxy
```

The image keeps Caddy's `XDG_CONFIG_HOME=/config` and `XDG_DATA_HOME=/data`
layout, sets `CADDY_DOCKER_CADDYFILE_PATH=/etc/caddy/Caddyfile` so
`docker-proxy` extends the bundled Caddyfile, and ships CA certificates,
`/etc/mime.types` and time zone data (`ZONEINFO=/share/zoneinfo`) plus BusyBox
for troubleshooting:

```sh
docker exec -it <container> sh
nslookup example.com
wget -qO- https://example.com
```

## Development

From the repository root:

```sh
nix build .#caddy-sn0wm1x
nix build .#caddy-sn0wm1x.image
nix build .#caddy-sn0wm1x.tests.integration
nix shell nixpkgs#nix-update -c nix-update --flake --use-update-script caddy-sn0wm1x
```

To refresh hashes after updating nixpkgs:

```sh
python3 pkgs/by-name/caddy-sn0wm1x/update.py --hash-only
```
