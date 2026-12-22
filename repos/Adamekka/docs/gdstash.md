# GD Stash

NexusMods only offers the GD Stash archive to signed-in users, so the archive is
committed to this repository and updated by hand.

## Finding a new release

The daily `Check GD Stash` workflow compares the packaged release with the latest
one on NexusMods. It fails when there is a new release to download. It passes
while NexusMods has that release quarantined, because its archive cannot be
downloaded yet.

Run the same check locally with:

```sh
scripts/update-gdstash --check
```

The script needs a [NexusMods API key](https://www.nexusmods.com/settings/api-keys)
in `NEXUSMODS_API_KEY`, or in a `.env` file created from `.env.example`. The
workflow reads it from the secret of the same name.

## Packaging it

Download the archive from
[NexusMods](https://www.nexusmods.com/grimdawn/mods/2), then run:

```sh
scripts/update-gdstash ~/Downloads/ARCHIVE.zip
```

The script refuses an archive whose SHA-256 differs from the one NexusMods lists
for the latest release. It then replaces the archive, updates the package, and
builds it. Commit the changes in `pkgs/gdstash`.
