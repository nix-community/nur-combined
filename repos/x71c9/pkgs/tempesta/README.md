<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)"
      srcset="https://raw.githubusercontent.com/x71c9/tempesta/HEAD/.github/logo-dark.svg">
    <source media="(prefers-color-scheme: light)"
      srcset="https://raw.githubusercontent.com/x71c9/tempesta/HEAD/.github/logo-light.svg">
    <img alt="Tempesta logo" width="160"
      src="https://raw.githubusercontent.com/x71c9/tempesta/HEAD/.github/logo-light.svg">
  </picture>
</div>

# Tempesta

Bookmark manager CLI written in Rust, inspired by [`pass`](https://www.passwordstore.org/).
Each bookmark is a TOML file in a directory tree (`~/.bookmark-store` by default),
optionally tracked with git and synced to a remote. A
[browser extension](https://github.com/x71c9/tempesta-browser-extension) for Firefox
and Chromium-based browsers reads and writes the same store.

https://github.com/user-attachments/assets/a68f5fe7-4438-4ec0-bf54-b11a2361c012

## Contents

- [Bookmark store](#bookmark-store)
- [Usage](#usage)
- [Configuration](#configuration)
- [Browser extension](#browser-extension)
- [Install](#install)
- [Shell completion](#shell-completion)
- [Aliases](#aliases)
- [fzf, wofi and rofi](#fzf-wofi-and-rofi)
- [License](#license)

## Bookmark store

The path of a bookmark is its name: `tempesta add search-engines/google ...`
writes `~/.bookmark-store/search-engines/google.toml`:

```toml
url = "https://google.com/"
tags = ["search"]
```

Bookmarks are plain files, so they can be read, edited, copied and versioned with
any other tool. With the git backend enabled, every change is a commit.

## Usage

### Init

```bash
tempesta init
```

Asks for the store directory, whether to track it with git and, with git, an optional
remote and its branch, then writes the [configuration](#configuration).

### Add a bookmark

```bash
tempesta add <path> <url> [tags...]

tempesta add search-engines/google "https://google.com/" search
```

### Get a bookmark

Prints the URL of the bookmark.

```bash
tempesta get <path>

tempesta get search-engines/google
```

### Open a bookmark

Opens the URL in the default browser.

```bash
tempesta open <path>

tempesta open search-engines/google
```

### List bookmarks

```bash
tempesta list [path]

tempesta list search-engines/
```

Without arguments it lists every bookmark. `--divisor` sets the separator between
the path and the URL (` :: ` by default):

```bash
tempesta list search-engines/ --divisor=" --- "
```

```text
search-engines/google --- https://google.com/
search-engines/duck --- https://duckduckgo.com/
```

### Update a bookmark

Replaces the URL and the tags.

```bash
tempesta update <path> <url> [tags...]

tempesta update search-engines/google "https://www.google.com/" search
```

### Edit a bookmark

Opens the bookmark file in `$EDITOR` (`nano` when it is not set).

```bash
tempesta edit <path>

tempesta edit search-engines/google
```

### Move a bookmark

```bash
tempesta move <from-path> <to-path>

tempesta move search-engines/google query-engines/google
```

### Remove a bookmark

```bash
tempesta remove <path>

tempesta remove search-engines/google
```

### Show the configuration

```bash
tempesta config
```

### Short commands

Every command also accepts its initial:

```text
[a]dd     -- Add a new bookmark
[c]onfig  -- Show the current configuration
[e]dit    -- Edit an existing bookmark
[g]et     -- Get an existing bookmark
[i]nit    -- Init the bookmark store
[l]ist    -- List bookmarks
[m]ove    -- Move a bookmark
[o]pen    -- Open a bookmark
[r]emove  -- Remove a bookmark
[u]pdate  -- Update an existing bookmark
```

```bash
tempesta o search-engines/google
tempesta r search-engines/google
```

## Configuration

The configuration file is `~/.config/tempesta/tempesta.toml`. A different file is
selected with the `--config` (or `-c`) global flag, accepted anywhere in the command
line, or with the `TEMPESTA_CONFIG` environment variable. The flag takes precedence
over the variable.

```bash
tempesta --config /path/to/tempesta.toml init
tempesta -c /path/to/tempesta.toml list
```

| Option           | Type   | Description |
| ---------------- | ------ | ----------- |
| dir              | string | Directory of the bookmark store |
| git              | bool   | Track the store with git: every change is a commit |
| remote           | string | Git remote (HTTPS or SSH URL); every change is pushed to it |
| pull_before_push | bool   | Requires `git` and `remote`: pull from the remote before every push |
| rebase_on_pull   | bool   | Requires `pull_before_push`: pull with rebase instead of fast-forward |

## Browser extension

The [tempesta-browser-extension](https://github.com/x71c9/tempesta-browser-extension)
for Firefox and Chromium-based browsers finds, opens and adds bookmarks in the same
store. It reads and writes it through `tempesta`, which acts as a
[native messaging host](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/Native_messaging).
It requires `tempesta` 0.3.0 or later; setting tags while adding a page
requires 0.5.0 or later.

| Browser | Store |
| ------- | ----- |
| Firefox | [addons.mozilla.org](https://addons.mozilla.org/firefox/addon/tempesta-browser-extension/) |
| Chromium, Chrome, Brave | [Chrome Web Store](https://chromewebstore.google.com/detail/mmghkkaaciolnpicbbmdhieeginfpkmf) |

Register the host for every installed browser:

```bash
tempesta native-host install
```

Or for a single browser (`firefox`, `chromium`, `chrome`, `brave`, `edge`,
`vivaldi`, `opera`):

```bash
tempesta native-host install --browser firefox
```

The manifest points to the first `tempesta` found in `$PATH`; `--path <bin>`
overrides it. `--print` writes the manifest to stdout instead of installing it,
for declarative setups such as Nix/home-manager:

```bash
tempesta native-host install --browser chromium --print
```

A home-manager example is in the
[extension README](https://github.com/x71c9/tempesta-browser-extension#declarative-setup-nix).

The browser starts `tempesta` with its default configuration, or with the one
in `TEMPESTA_CONFIG` when that variable is set in the browser environment.

## Install

### NixOS/Nix (NUR)

```bash
# Direct install
nix-env -iA nur.repos.x71c9.tempesta -f '<nixpkgs>'

# NixOS configuration
environment.systemPackages = [ nur.repos.x71c9.tempesta ];

# Home Manager
home.packages = [ pkgs.nur.repos.x71c9.tempesta ];
```

### Arch Linux (AUR)

```bash
yay -S tempesta
```

### macOS (Homebrew)

```bash
brew install x71c9/x71c9/tempesta
```

The NUR, AUR and Homebrew packages install shell completions for bash, zsh and
fish, plus the `t` and `tmps` commands as aliases of `tempesta`. Completion
works for all three names.

### Cargo

```bash
cargo install tempesta
```

### Binaries

Prebuilt binaries for Linux and macOS (x86_64 and aarch64) are attached to every
[release](https://github.com/x71c9/tempesta/releases/latest).

### Build from source

Requires a Rust toolchain ([rustup](https://rustup.rs/)).

```bash
git clone https://github.com/x71c9/tempesta
cd tempesta
cargo build --release
./target/release/tempesta

# or install it in ~/.cargo/bin
cargo install --path .
```

## Shell completion

Bash (requires the `bash-completion` package):

```bash
# current shell
source <(tempesta completion bash)
# every new shell
echo "source <(tempesta completion bash)" >> ~/.bashrc
```

Zsh:

```bash
# current shell
source <(tempesta completion zsh)
# every new shell
echo '[[ $commands[tempesta] ]] && source <(tempesta completion zsh)' >> ~/.zshrc
```

Fish:

```bash
echo 'tempesta completion fish | source' > ~/.config/fish/completions/tempesta.fish
```

## Aliases

Packages installed from NUR, AUR or Homebrew already provide `t` and `tmps`
as symlinks to `tempesta`, with completion for each name.

When building from source, the same names can be added as shell aliases. The
completion scripts printed by `tempesta completion <shell>` register
`tempesta`, `t` and `tmps`, so once the script is sourced (see
[Shell completion](#shell-completion)) the aliases complete as well:

```bash
alias t='tempesta'
alias tmps='tempesta'
```

A different alias name is registered after sourcing the completion script:

```bash
# bash
alias bm='tempesta'
complete -F _tempesta bm

# zsh
alias bm='tempesta'
compdef _tempesta bm

# fish
alias bm='tempesta'
complete -c bm --wraps tempesta
```

## fzf, wofi and rofi

`tempesta list` prints one bookmark per line, so it can be piped into a picker and
back into `tempesta open`.

fzf:

```bash
tempesta list | fzf | sed 's/ *::.*//' | xargs tempesta open
```

As an alias:

```bash
alias tempo="tempesta list | fzf | sed 's/ *::.*//' | xargs tempesta open"
```

wofi:

```bash
tempesta list | wofi --dmenu --insensitive | sed 's/ *::.*//' | xargs tempesta open
```

rofi:

```bash
tempesta list | rofi -dmenu -i -p "tempesta" | sed 's/ *::.*//' | xargs tempesta open
```

## License

[MIT](LICENSE)

### Credits

Logo: [jacopotripodi.com](https://www.jacopotripodi.com/)
