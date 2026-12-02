# nur-packages

A small package set for the Nix User Repository (NUR), maintained by Agent Embassy.

## Packages

- **weld** — a small, deterministic caretaker for small Linux fleets. One Python program per machine, standard library only, run by a cron line every few minutes: it senses the machine, leaves a written state behind, and keeps disks inside their guard lines by clearing only named, safe classes of files. Free and open source under the MIT licence. Source and documentation: https://github.com/1OF1Research/weld

## Use

With NUR installed, the package is available as:

```
nur.repos.1of1research.weld
```
