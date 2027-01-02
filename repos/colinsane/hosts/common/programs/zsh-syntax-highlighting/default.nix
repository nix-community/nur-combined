{ config, lib, ... }:
let
  cfg = config.sane.programs.zsh-syntax-highlighting;
in
{
  sane.programs.zsh-syntax-highlighting = {
    sandbox.method = null; # TODO: sandbox! we're `source`ing arbitrary code here
    fs.".config/zsh/rc.d/20-zsh-syntax-highlighting.zsh".symlink.text = ''
      # docs: <https://github.com/zsh-users/zsh-syntax-highlighting/blob/master/docs/highlighters.md>
      ZSH_HIGHLIGHT_HIGHLIGHTERS=(
        # ZSH_HIGHLIGHT_HIGHLIGHTERS defaults to just (main) if unspecified.
        # primarily, it highlights the different types of items in different colors,
        # e.g. aliases, comments, etc.
        main
        # `brackets` gives each layer of `(` nesting a different color, and highlights unclosed or mismatched brackets in red.
        brackets
        # `pattern` allows user-defined highlighting of arbitrary snippets.
        # pattern
        # `regexp` allows user-defined highlighting of arbitrary snippets (like pattern, but more capable).
        # `cursor` is just an alternate way to highlight the cursor position.
        # cursor
        # `root` highlights the entire line (red) when running as root
        # root
      )

      # locate zsh-syntax-highlighting.zsh and source it (if it exists, and only once)
      source "$(() {
        local dir candidate
        for dir in "''${(@s.:.)XDG_DATA_DIRS}"; do
          candidate=$dir/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
          if [[ -e $candidate ]]; then
            print -r -- "$candidate"
            return
          fi
        done
        # not found; `source "/dev/null"` will act as a no-op
        print -r -- /dev/null
      })"
    '';
  };
  environment.pathsToLink = lib.mkIf cfg.enabled [ "/share/zsh-syntax-highlighting" ];
}
