version = "1.0.0"
author = "trev"
description = "mkNimPackage fixture"
license = "MIT"
srcDir = "src"
bin = @["fixture"]

requires "nim >= 2.2.0"
requires "jsony >= 1.1.6"
taskRequires "test", "unittest2 >= 0.3.1"
