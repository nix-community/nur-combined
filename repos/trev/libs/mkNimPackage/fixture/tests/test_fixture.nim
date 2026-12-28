import unittest2

import fixture

suite "greet":
  test "reads the name":
    check greet("""{"name": "nix"}""") == "hello from nix"
