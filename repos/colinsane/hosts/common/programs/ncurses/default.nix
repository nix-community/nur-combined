# <https://invisible-island.net/ncurses/>
# provides: `clear`, `reset`, `tabs`, `tic`, `tput`, `tset`, `infocmp`, ...
{ ... }:
{
  sane.programs.ncurses = {
    # compiled terminfo entries hardcode $out/share/tabset/... by absolute path,
    # which the default `wrappedDerivation` wrapper would reject
    sandbox.wrapperType = "inplace";
    # support: `tic /path/to/foo.src`, `infocmp -A /path/to/terminfo`
    sandbox.autodetectCliPaths = "existing";
    # `tic` compiles terminfo entries to ~/.terminfo by default
    sandbox.extraHomePaths = [
      ".terminfo"
    ];
  };
}
