# UniRate NUR packages

[Nix User Repository](https://github.com/nix-community/NUR) packages for [UniRate API](https://unirateapi.com), the currency exchange rate and EU VAT rate API.

| Package | Description |
|---|---|
| `unirate-cli` | `unirate` command: convert amounts, print current exchange rates, list currencies ([source](https://github.com/UniRate-API/unirate-cli)) |

## Use

```sh
# once this repo is in NUR
nix-shell -p nur.repos.unirate.unirate-cli
# or straight from this repo
nix-build -A unirate-cli && ./result/bin/unirate version
```

`unirate` needs `UNIRATE_API_KEY`: get a free key at [unirateapi.com](https://unirateapi.com).

```sh
export UNIRATE_API_KEY=...
unirate convert 100 USD EUR
unirate rate GBP JPY
```

Built from source with `buildGoModule`; the CLI's only Go dependency is the UniRate Go client, which uses the standard library only.

MIT licensed.
