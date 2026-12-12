#!/usr/bin/env python3
"""Regression test: pyserial close() during readline() must not crash the reader.

pyserial's read() checks self.is_open and then calls os.read(self.fd, ...).
pyserial's close() sets self.fd = None, so a disconnect that races with the
reader thread raises TypeError("'NoneType' object cannot be interpreted as an
integer") inside readline(). CharTTY must treat that like any other read error
and shut the loop down instead of letting the thread die with a traceback.
"""

import importlib.util
import queue
import sys
import threading

source, = sys.argv[1:]
spec = importlib.util.spec_from_file_location("chartty", source)
module = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = module
spec.loader.exec_module(module)


class ConnectionClosedMidRead:
    in_waiting = 0

    def readline(self):
        raise TypeError("'NoneType' object cannot be interpreted as an integer")


app = module.CharTTYApp.__new__(module.CharTTYApp)
app.serial_connection = ConnectionClosedMidRead()
app.serial_stop_event = threading.Event()
app.serial_generation = 1
app.serial_queue = queue.Queue()

module.CharTTYApp._read_serial_loop(app, 1)

messages = []
while not app.serial_queue.empty():
    messages.append(app.serial_queue.get_nowait())

assert [kind for _, kind, _ in messages] == ["error", "closed"], messages
assert "NoneType" in messages[0][2], messages
print("serial close race reported and loop stopped:", messages[0][2])
