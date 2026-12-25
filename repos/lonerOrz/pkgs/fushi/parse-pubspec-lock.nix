# Parses pub's 2-space-indented pubspec.lock YAML at eval time.

text:

let
  lines = builtins.filter (s: !(builtins.isList s) && s != "") (
    builtins.filter (s: !(builtins.isList s)) (builtins.split "\n" text)
  );
  trimLeft =
    s:
    if builtins.stringLength s > 0 && builtins.substring 0 1 s == " " then
      trimLeft (builtins.substring 1 (builtins.stringLength s - 1) s)
    else
      s;
  indent = l: builtins.stringLength l - builtins.stringLength (trimLeft l);
  keyAt =
    i:
    let
      m = builtins.match " *([A-Za-z0-9_.+-]+): *(.*)" (builtins.elemAt lines i);
    in
    if m == null then
      null
    else
      {
        key = builtins.elemAt m 0;
        rest = builtins.elemAt m 1;
      };
  parseBlock =
    start: end: baseIndent:
    builtins.foldl' (
      acc: x:
      let
        i = start + x;
        kv = keyAt i;
      in
      if i >= end || kv == null || indent (builtins.elemAt lines i) != baseIndent then
        acc
      else
        let
          stops = builtins.filter (
            k:
            i + 1 + k < end
            && indent (builtins.elemAt lines (i + 1 + k)) <= baseIndent
            && keyAt (i + 1 + k) != null
          ) (builtins.genList (id: id) (end - i - 1));
          childEnd = if stops == [ ] then end else i + 1 + builtins.head stops;
          scalar =
            if kv.rest == "true" then
              true
            else if kv.rest == "false" then
              false
            else if builtins.match "\"[^\"]*\"" kv.rest != null then
              builtins.substring 1 (builtins.stringLength kv.rest - 2) kv.rest
            else
              kv.rest;
          value = if kv.rest != "" then scalar else parseBlock (i + 1) childEnd (baseIndent + 2);
        in
        acc // { ${kv.key} = value; }
    ) { } (builtins.genList (id: id) (end - start));
in
parseBlock 0 (builtins.length lines) 0
