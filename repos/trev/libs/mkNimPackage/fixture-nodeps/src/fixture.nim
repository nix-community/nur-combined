## Greets nim.

proc greet*(): string =
  ## Returns a greeting.
  "hello from nim"

when isMainModule:
  echo greet()
