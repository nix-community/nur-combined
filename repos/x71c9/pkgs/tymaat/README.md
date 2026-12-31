<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)"
      srcset="https://raw.githubusercontent.com/x71c9/tymaat/HEAD/.github/logo-dark.svg">
    <source media="(prefers-color-scheme: light)"
      srcset="https://raw.githubusercontent.com/x71c9/tymaat/HEAD/.github/logo-light.svg">
    <img alt="Tymaat logo" width="360"
      src="https://raw.githubusercontent.com/x71c9/tymaat/HEAD/.github/logo-light.svg">
  </picture>
</div>

# tymaat

`tym` develops software with an AI agent from a human-written
specification. The specification lives in `.ty` files split into sections,
in short plain text. The agent writes the code and the tests of the
sections that changed since the last accepted build, on a separate branch;
the developer reads the report and accepts, discards or keeps the build.
Every test is linked to its section; the decisions the specification leaves
to the agent are recorded as ADRs, and the smaller choices are shown while
it works.

Status: 0.1.0, experimental. The commands and the files of a project may
still change between versions.

## Why

- Hidden decisions: the agent decides what nobody asked; here those
  decisions become ADRs, listed in the report of the build.
- Too much code to review: the agent builds only the sections that changed,
  and by default only what the specification says (`scope = minimal`).
- Lost intentions: the specification stays short, written by the developer,
  versioned with the code; it is not generated.
- Bugs hard to trace: a failing test names its section, the section names
  the code and the decisions behind it.

## Requirements

- Linux or macOS.
- `git`.
- [Claude Code](https://docs.claude.com/en/docs/claude-code) (`claude`),
  logged in. `tym` runs it with `claude -p`.
- For the tests of the project: any test command that writes a JUnit report.
  The agent proposes it at the first build.

## Install

The binary is `tymaat`; the packages also install the short name `tym`, a
link to it, with the completion of bash, zsh and fish for both names.

Homebrew (macOS and Linux):

```sh
brew install x71c9/x71c9/tymaat
```

Arch Linux, from the AUR: `tymaat` (built from the source) or `tymaat-bin`.

Nix, from [NUR](https://github.com/x71c9/nur-packages)
(`nur.repos.x71c9.tymaat`) or from the flake of this repository, which also
installs the Neovim, Vim and Emacs files:

```sh
nix profile install github:x71c9/tymaat
```

Cargo, with Rust 1.88 or newer:

```sh
cargo install --locked tymaat
```

Cargo installs only `tymaat`; `tymaat setup` adds `tym` next to it.

Prebuilt binaries for Linux (x86_64, aarch64) and macOS (x86_64, arm64) are
attached to each [release](https://github.com/x71c9/tymaat/releases); the
archive holds `tymaat`, and `tymaat setup` adds `tym` next to it:

```sh
curl -LO https://github.com/x71c9/tymaat/releases/latest/download/tymaat-x86_64-unknown-linux-gnu.tar.gz
tar -xzf tymaat-x86_64-unknown-linux-gnu.tar.gz
install -m 755 tymaat ~/.local/bin/
```

### Shell and editors

```sh
tym setup
```

`tym setup` finds the shells (bash, zsh, fish) and the editors on the
machine, lists what it will write, and applies it after one confirmation:

| Found | Installed |
|---|---|
| bash, zsh | a block in `~/.bashrc` (`~/.bash_profile` on macOS) or `~/.zshrc` that loads the completion |
| fish | `~/.config/fish/completions/tym.fish` and `tymaat.fish` |
| Neovim | `~/.local/share/nvim/site/plugin/tymaat.lua`, loaded at start: colors and language server (Neovim 0.11 or later) |
| Vim | `~/.vim/ftdetect`, `syntax` and `plugin`: colors, and the language server with vim-lsp |
| VS Code, VSCodium, Cursor, Windsurf | the extension `x71c9.tymaat`, from the marketplace or from the release |
| Helix | a block in `~/.config/helix/languages.toml` |
| Emacs | `tymaat-mode.el` and a line in the init file: colors, and the language server with eglot |
| JetBrains IDEs | the instruction to install the plugin `tymaat` from the Marketplace |
| BBEdit | `tymaat.plist` in `~/Library/Application Support/BBEdit/Language Modules/`: colors, sections in the function menu and the language server (BBEdit 14 or later) |

A file that cannot be changed, such as a `.bashrc` written by Nix, is left as
it is, and the lines to add to its configuration are printed. Before a file
of the user changes, a copy goes to `~/.config/tymaat/backups/`.
`tym setup --dry-run` only lists the changes; `tym setup --remove` takes
away everything it installed.

The completion offers the commands and options, and the values of the
project in the current folder: the names of `tym run`, the builds of
`tym show` and `tym rollback`, the kept branches of `tym merge` and
`tym discard`, the `.ty` files of `tym format`.

## Quick start

```sh
mkdir greeter && cd greeter
tym init                 # creates git, tymaat.ini, spec/main.ty, .gitignore
$EDITOR spec/main.ty     # write the specification
tym check                # checks the .ty files, lists the sections to build
tym build                # offers to commit the changes, then the agent builds
                         # the sections on a branch; accept, discard or keep
tym test                 # runs the tests, each failure linked to its section
```

A specification:

```
[title]
greeter

[greet]
greet(name) returns "Hello, <name>!".
An empty name gives "Hello, world!".

--- examples
Ada -> Hello, Ada!
(empty) -> Hello, world!
---

[farewell]
farewell(name) returns the text of [[greet]] with "Hello" replaced by "Bye".
```

## Commands

| Command | What it does |
|---|---|
| `tym init` | Prepares a project: git, `tymaat.ini`, `spec/main.ty`, `.gitignore`. Never overwrites a file, never commits. |
| `tym check` | Checks the specification and lists the sections to build. No AI. |
| `tym build` | The agent writes code and tests of the sections to build, on a branch `tym/build-<time>` in a worktree in the cache; then accept, discard or keep. `--scope minimal\|complete` for one build. |
| `tym show` | Prints again the report of a build: from a list, `-1` for the latest, or a time. |
| `tym test` | Runs the tests, links every failure to its section, and checks that the tests of the author examples fail when the expected output changes (`--fast` skips it). No AI. |
| `tym run <name>` | Runs a command of the project described in a section `[run.<name>]`, for example `tym run deploy`. |
| `tym merge` | Accepts a kept build. |
| `tym discard` | Deletes a kept or interrupted build. |
| `tym rollback` | Brings specification, code and `.tym/` back to an accepted build, with a new commit. |
| `tym format` | Rewrites the layout of the `.ty` files (width, blank lines, spaces). |
| `tym propose` | Experimental: turns a problem (text, log, screenshot) into at most 3 short changes to the specification, accepted one by one. |
| `tym lsp` | Language server of the `.ty` files for editors. |
| `tym setup` | Installs the completion of the shells and the support of the editors found; `--remove` takes it away. |
| `tym completion <shell>` | Prints the completion of bash, zsh or fish, for `tym` and `tymaat`. |

`tym <command> --help` describes the options of each command.

## The .ty format

Only a few constructs have a meaning for `tym`; everything else is free
text, data included.

- `[a.b.c]` alone on a line starts the section `a.b.c`. Upper and lower case
  matter: `[Process]` and `[process]` are different sections.
- `[[a.b]]` refers to a section of any file, by its full path or by its last
  segments when they are unique. A section that cites a changed section is
  built again.
- `[title]` holds the name of the project.
- `[run.<name>]` describes a command of the project for `tym run`.
- A line `--- <name>` starts a part of text that editors color differently,
  and `---` alone ends it. `--- examples` holds examples written by the
  developer: the agent turns them into tests, and `tym test` checks that the
  tests depend on them.
- A line that starts with `;` is a comment for human readers. It belongs to
  no section: the agent does not read it as specification, it is not part
  of any fingerprint, and changing it rebuilds nothing. A `;` elsewhere in a
  line is text.

## Files of a project

```
tymaat.ini          configuration: test command, folders, agent, scope, format
spec/*.ty           the specification, written by the developer
code/               the code and the tests, written by the agent
adr/NNNN-*.md       decisions (ADR), by the developer or the agent
.tym/               state of the builds: fingerprints of the sections, files
                    touched, author examples, reports of the builds
```

Every key of `tymaat.ini` is described in
[docs/tymaat-ini.md](docs/tymaat-ini.md).

## Build

1. `tym build` starts from a clean git tree, and offers to commit the
   changes when there are any.
2. A first call to the agent, without tools, looks for contradictions in the
   specification; any stops the build before a change.
3. The agent works on a branch, in a worktree in the cache; the repository
   of the developer is not touched.
4. `tym` runs the tests again and checks that the specification,
   `tymaat.ini` and the examples are untouched.
5. The result is committed on the branch, with a report: tests of the built
   sections, other files, decisions of the agent, what is left to specify,
   time and tokens.
6. The build is accepted, discarded, or kept to be inspected and accepted
   later with `tym merge`. Ctrl-C during the build leaves the repository as
   it was.

Test names start with the section path, for example
`[errors.missing-url] answers 400`: this links each test to its section.

## tym propose (experimental)

```sh
tym propose "a blank name breaks the greeting"
tym propose --from-file error.log --from-file screen.png "since the last deploy"
cat error.log | tym propose
tym propose              # text box: Ctrl+V pastes an image, Ctrl+G opens the editor
```

The agent works on a copy of the working tree, uncommitted changes included,
and changes only the `.ty` files there. Each change is shown in the terminal
with the lines around it and accepted, rejected or edited in the editor.
Nothing is written before the end, and nothing is committed. Input files are
logged in `.git/tym/`: logs and tickets may contain secrets.

## Editors

`tym lsp` gives colors, go to definition of `[[...]]`, hover, references,
completion, diagnostics and formatting to any editor with the Language
Server Protocol. `tym setup` installs it in the editors found; the files
for Neovim, Vim, VS Code, the JetBrains IDEs, Helix, Emacs and BBEdit are in
[editors/](editors/README.md).

## Roadmap

- An extension for Zed, with a tree-sitter grammar of the `.ty` files.
- Codex as an agent, besides Claude Code.
- `tym discard --archive`, to keep a discarded build as a tag.
- Integration tests against a deployed environment.
- `tym ask`, a read-only command to investigate a problem.

## License

[MIT](LICENSE)
