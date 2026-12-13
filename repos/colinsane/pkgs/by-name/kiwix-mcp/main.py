#!/usr/bin/env python3
import runpy

# re-exec into `server.py` in a way that triggers its `if __name__ == '__main__'` block.
# `alter_sys=True` makes `sys.argv[0]` and `sys.modules['__main__']` behave the same as for a direct exec.
# better, would be to wrap server.py directly, but that would make it not `import`able from other Python libraries.
runpy.run_module("server", run_name="__main__", alter_sys=True)
