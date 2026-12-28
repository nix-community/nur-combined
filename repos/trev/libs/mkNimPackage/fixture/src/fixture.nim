## Greets the name in a JSON object.

import std/os

import jsony

const NimblePkgVersion {.strdefine.} = "unknown"

type Greeting = object
  name: string

proc greet*(json: string): string =
  ## Returns a greeting for the name in `json`.
  "hello from " & json.fromJson(Greeting).name

when isMainModule:
  if paramCount() > 0 and paramStr(1) == "--version":
    echo NimblePkgVersion
  else:
    echo greet("""{"name": "nim"}""")
