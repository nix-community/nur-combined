# equivalent to:
# - `import (builtins.toFile "fromNix.nix" str)`
#
# i.e. this is like the `eval` function in other languages.
# we implement this *without* `builtins.toFile` specifically for the NUR,
# as their CR runs with a read-only store
#
# to that end, this implements only a limited set of nix
{ lib }:
let
  identRe = "[a-zA-Z_][a-zA-Z0-9_'-]*";
  ws = "[[:space:]]*";

  # supported constructs:
  # - attribute path: `foo`, `foo.bar.baz`
  # - function: `arg: <expr>`
  # - lists: `[ <item> ... ]`
  eval =
    env: expr:
    let
      attrPathMatch = builtins.match "^${ws}(${identRe}(\\.${identRe})*)${ws}$" expr;
      fnMatch = builtins.match "^${ws}(${identRe})${ws}:(.*)$" expr;
      listMatch = builtins.match "^${ws}\\[(.*)]${ws}$" expr;
    in
    if attrPathMatch != null then
      let
        attrPath = builtins.elemAt attrPathMatch 0;
      in
      lib.attrByPath (lib.splitString "." attrPath) (throw "fromNix: cannot find attribute '${attrPath}'")
        env
    else if fnMatch != null then
      let
        argName = builtins.elemAt fnMatch 0;
        body = builtins.elemAt fnMatch 1;
      in
      arg: eval (env // { ${argName} = arg; }) body
    else if listMatch != null then
      let
        body = builtins.elemAt listMatch 0;
        items = builtins.filter (s: builtins.isString s && s != "") (builtins.split "[[:space:]]+" body);
      in
      map (eval env) items
    else
      throw "fromNix: unsupported Nix expression: ${expr}";
in
eval { }
