# nur-packages

**My personal [NUR](https://github.com/nix-community/NUR) repository**

## Packages

- `csv-cleaner-lite` — free lite CSV cleaner CLI (up to 50 data rows):
  trims whitespace, drops empty rows/columns, removes exact duplicates.
  Homepage: https://bailey3039.github.io/csv-cleaner-toolkit/
  Full version (unlimited rows, USD 19): https://payhip.com/b/QKy7D

## Usage via NUR

```console
$ nix-shell -p nur.repos.bailey3039.csv-cleaner-lite
$ csv-cleaner-lite --help
```

Or directly from the upstream flake:

```console
$ nix run github:bailey3039/csv-cleaner-toolkit -- --help
```
