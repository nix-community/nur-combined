# Compare two nix-eval-jobs JSONL outputs ($base and $head).

def to_map:
  map({
    key: (.attr // (.attrPath // ["<unknown>"] | join("."))),
    value: { drvPath, error }
  })
  | from_entries;

($base | to_map) as $b
| ($head | to_map) as $h
| [$h | to_entries[] | { attr: .key } + .value] as $new
| {
    removed: (($b | keys) - ($h | keys)),
    errors: [$new[] | select(.error != null and .error != $b[.attr].error)] | sort_by(.attr),
    # Attributes sharing a derivation are built once and listed as aliases.
    build: (
      [$new[] | select(.error == null and .drvPath != $b[.attr].drvPath)]
      | group_by(.drvPath)
      | map((map(.attr) | sort) as $attrs | {
          drvPath: .[0].drvPath,
          attr: $attrs[0],
          label: ($attrs[0] + if $attrs[1:] == [] then "" else " (\($attrs[1:] | join(", ")))" end)
        })
      | sort_by(.attr)
    )
  }
