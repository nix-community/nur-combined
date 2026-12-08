"""Runs OSC 8 scenarios through tmux and/or mosh and records what the outer terminal receives.

For every scenario and layer stack it writes <out>/<layers>/<scenario>/stream.bin, the bytes the
outermost program wrote to its terminal, and checks.json, the checkpoints: an offset into the
stream and, for every cell of the outer screen, the expected character and link.
"""

import argparse
import concurrent.futures
import fcntl
import json
import os
import pty
import re
import select
import shutil
import signal
import struct
import subprocess
import sys
import tempfile
import termios
import threading
import time
import traceback

import scenarios
import vtmodel

ROWS, COLS = 24, 80
HERE = os.path.dirname(os.path.abspath(__file__))

LAYERS = {
    "direct": [],
    "tmux": ["tmux"],
    "mosh": ["mosh"],
    "mosh-tmux": ["mosh", "tmux"],
}


class Skip(Exception):
    pass


class Pane:
    def __init__(self, name, top, left, rows, cols):
        self.name = name
        self.top = top
        self.left = left
        self.screen = vtmodel.Screen(rows, cols)
        self.fd_in = None
        self.fd_ack = None

    def __getattr__(self, attr):
        return getattr(self.screen, attr)


class Run:
    def __init__(self, layers, workdir, tmux_conf):
        self.layers = layers
        self.workdir = workdir
        self.ctl = os.path.join(workdir, "ctl")
        os.makedirs(self.ctl)
        self.tmux_sock = os.path.join(workdir, "tmux.sock")
        self.tmux_conf = tmux_conf
        self.buf = bytearray()
        self.lock = threading.Lock()
        self.last_output = time.monotonic()
        self.checkpoints = []
        self.panes = []
        self.windows = []  # list of lists of panes
        self.current_window = 0
        self.mosh_pid = None
        self.child = None
        self.counter = 0
        self.idle = 0.6 if "mosh" in layers else 0.25

    # --- process plumbing ---

    def app_cmd(self, name):
        return [sys.executable, os.path.join(HERE, "app.py"), self.ctl, name]

    def tmux(self, *args, check=True):
        return subprocess.run(
            ["tmux", "-S", self.tmux_sock, "-f", self.tmux_conf, *args],
            check=check,
            capture_output=True,
            text=True,
            env=self.env(),
        ).stdout

    def env(self):
        env = dict(os.environ)
        env.update(
            TERM="xterm-256color",
            LANG="C.UTF-8",
            LC_ALL="C.UTF-8",
            MOSH_PREDICTION_DISPLAY="never",
        )
        env.pop("TMUX", None)
        return env

    def new_fifos(self, name):
        for suffix in (".in", ".ack"):
            os.mkfifo(os.path.join(self.ctl, name + suffix))

    def start(self):
        name = self.next_name()
        self.new_fifos(name)
        inner = self.app_cmd(name)
        if "tmux" in self.layers:
            inner = [
                "tmux",
                "-S",
                self.tmux_sock,
                "-f",
                self.tmux_conf,
                "new-session",
                "-s",
                "osc8",
                "-n",
                name,
                " ".join(map(shlex_quote, inner)),
            ]
        if "mosh" in self.layers:
            out = subprocess.run(
                [
                    "mosh-server",
                    "new",
                    "-i",
                    "127.0.0.1",
                    "-p",
                    "60000:61000",
                    "-l",
                    "LANG=C.UTF-8",
                    "--",
                    *inner,
                ],
                capture_output=True,
                text=True,
                env=self.env(),
                timeout=30,
            )
            m = re.search(r"MOSH CONNECT (\d+) (\S+)", out.stdout)
            if not m:
                raise RuntimeError(f"mosh-server failed: {out.stdout!r} {out.stderr!r}")
            pid = re.search(r"pid = (\d+)", out.stderr)
            self.mosh_pid = int(pid.group(1)) if pid else None
            env = self.env()
            env["MOSH_KEY"] = m.group(2)
            self.spawn(["mosh-client", "127.0.0.1", m.group(1)], env)
        else:
            self.spawn(inner, self.env())
        if self.layers:
            self.wait_output()
        if "tmux" in self.layers:
            pane = self.pane_from_tmux(name)
        else:
            pane = Pane(name, 0, 0, ROWS, COLS)
        self.panes.append(pane)
        self.windows.append([pane])
        self.open_pane(pane)
        # mosh-server writes a newline into a new session before the app runs
        self.send(pane, pane.ed(2) + pane.cup(0, 0))
        return pane

    def spawn(self, argv, env):
        pid, fd = pty.fork()
        if pid == 0:
            try:
                fcntl.ioctl(
                    0, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0)
                )
                os.execvpe(argv[0], argv, env)
            finally:
                os._exit(127)
        fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))
        self.child = pid
        self.master = fd
        threading.Thread(target=self.reader, daemon=True).start()

    def reader(self):
        while True:
            try:
                data = os.read(self.master, 65536)
            except OSError:
                return
            if not data:
                return
            with self.lock:
                self.buf += data
                self.last_output = time.monotonic()

    def wait_output(self, timeout=20):
        deadline = time.monotonic() + timeout
        while not self.buf:
            if time.monotonic() > deadline:
                raise RuntimeError("no output from the outer program")
            time.sleep(0.05)

    def settle(self, timeout=15):
        time.sleep(self.idle / 2)
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            with self.lock:
                quiet = time.monotonic() - self.last_output
            if quiet >= self.idle:
                return
            time.sleep(0.05)
        raise RuntimeError("output did not settle")

    def open_pane(self, pane):
        deadline = time.monotonic() + 20
        while True:
            try:
                pane.fd_in = os.open(
                    os.path.join(self.ctl, pane.name + ".in"),
                    os.O_WRONLY | os.O_NONBLOCK,
                )
                break
            except OSError:
                if time.monotonic() > deadline:
                    raise RuntimeError(
                        f"app {pane.name} did not start; output so far: {bytes(self.buf)[-500:]!r}"
                    )
                time.sleep(0.05)
        fcntl.fcntl(pane.fd_in, fcntl.F_SETFL, 0)
        pane.fd_ack = os.open(os.path.join(self.ctl, pane.name + ".ack"), os.O_RDONLY)

    def next_name(self):
        self.counter += 1
        return f"p{self.counter}"

    def pane_from_tmux(self, name):
        # Under mosh the tmux server starts some time after mosh-client's first output.
        deadline = time.monotonic() + 20
        out = ""
        while time.monotonic() < deadline:
            out = self.tmux(
                "list-panes",
                "-a",
                "-F",
                "#{window_name} #{pane_top} #{pane_left} #{pane_height} #{pane_width}",
                check=False,
            )
            for line in out.splitlines():
                wname, top, left, h, w = line.split()
                if wname == name:
                    return Pane(name, int(top), int(left), int(h), int(w))
            time.sleep(0.1)
        raise RuntimeError(f"pane {name} not found in {out!r}")

    def stop(self):
        if "tmux" in self.layers:
            self.tmux("kill-server", check=False)
        if self.mosh_pid:
            try:
                os.kill(self.mosh_pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
        if self.child:
            try:
                os.kill(self.child, signal.SIGTERM)
            except ProcessLookupError:
                pass
            for _ in range(50):
                if os.waitpid(self.child, os.WNOHANG)[0]:
                    break
                time.sleep(0.05)
            else:
                os.kill(self.child, signal.SIGKILL)
                os.waitpid(self.child, 0)

    # --- scenario API ---

    def send(self, pane, data):
        pane.screen.check_invariants()
        os.write(pane.fd_in, struct.pack("<I", len(data)) + data)
        if os.read(pane.fd_ack, 1) != b"k":
            raise RuntimeError("app died")
        self.settle()

    def require_tmux(self):
        if "tmux" not in self.layers:
            raise Skip("needs tmux")

    def new_window(self):
        self.require_tmux()
        name = self.next_name()
        self.new_fifos(name)
        self.tmux(
            "new-window", "-n", name, " ".join(map(shlex_quote, self.app_cmd(name)))
        )
        pane = self.pane_from_tmux(name)
        self.panes.append(pane)
        self.windows.append([pane])
        self.current_window = len(self.windows) - 1
        self.open_pane(pane)
        self.settle()
        return pane

    def select_window(self, index):
        self.require_tmux()
        self.tmux("select-window", "-t", self.windows[index][0].name)
        self.current_window = index
        self.settle()

    def split(self, pane):
        """Splits the window of a pane that has not drawn anything yet; returns both new panes."""
        self.require_tmux()
        name = self.next_name()
        self.new_fifos(name)
        self.tmux(
            "split-window",
            "-h",
            "-t",
            pane.name,
            " ".join(map(shlex_quote, self.app_cmd(name))),
        )
        out = self.tmux(
            "list-panes",
            "-t",
            pane.name,
            "-F",
            "#{pane_index} #{pane_top} #{pane_left} #{pane_height} #{pane_width}",
        )
        geo = [tuple(map(int, line.split()[1:])) for line in out.splitlines()]
        geo.sort(key=lambda g: g[1])
        (t0, l0, h0, w0), (t1, l1, h1, w1) = geo
        pane.top, pane.left, pane.screen = t0, l0, vtmodel.Screen(h0, w0)
        new = Pane(name, t1, l1, h1, w1)
        for win in self.windows:
            if pane in win:
                win.append(new)
        self.panes.append(new)
        self.open_pane(new)
        self.settle()
        return new

    def check(self, name):
        self.settle()
        urls = []
        text = [[None] * COLS for _ in range(ROWS)]
        link = [[-1] * COLS for _ in range(ROWS)]
        for pane in self.windows[self.current_window]:
            for y, row in enumerate(pane.screen.expected()):
                for x, (ch, url) in enumerate(row):
                    if not konsole_accepts(url):
                        url = None
                    if url is not None and url not in urls:
                        urls.append(url)
                    text[pane.top + y][pane.left + x] = ch
                    link[pane.top + y][pane.left + x] = (
                        urls.index(url) if url is not None else -1
                    )
        with self.lock:
            offset = len(self.buf)
        self.checkpoints.append(
            {"name": name, "offset": offset, "urls": urls, "text": text, "link": link}
        )

    def write(self, outdir):
        os.makedirs(outdir, exist_ok=True)
        with open(os.path.join(outdir, "stream.bin"), "wb") as f:
            f.write(self.buf)
        with open(os.path.join(outdir, "checks.json"), "w") as f:
            json.dump(
                {"lines": ROWS, "columns": COLS, "checkpoints": self.checkpoints}, f
            )


def konsole_accepts(url):
    """Konsole's default escaped link schemas, with file:// only for this host."""
    if url is None:
        return False
    return url.startswith(("http://", "https://", "file:///", "file://localhost/"))


def shlex_quote(s):
    import shlex

    return shlex.quote(s)


def run_one(layer_name, scen_name, fn, outroot, tmux_conf):
    work = tempfile.mkdtemp(prefix="osc8-", dir=os.environ.get("TMPDIR"))
    run = Run(LAYERS[layer_name], work, tmux_conf)
    try:
        main = run.start()
        fn(run, main)
        run.write(os.path.join(outroot, layer_name, scen_name))
        return "ok"
    except Skip:
        return "skip"
    finally:
        run.stop()
        shutil.rmtree(work, ignore_errors=True)


def run_job(job):
    layer_name, scen_name, nfuzz, fuzz_start, out, tmux_conf = job
    fn = scenarios.all_scenarios(nfuzz, fuzz_start)[scen_name]
    t = time.monotonic()
    try:
        res = run_one(layer_name, scen_name, fn, out, tmux_conf)
    except Exception:
        res = "ERROR\n" + traceback.format_exc()
    return f"{layer_name}/{scen_name}", res, time.monotonic() - t


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--layers", default=",".join(LAYERS))
    ap.add_argument("--only", default=None, help="regex on scenario names")
    ap.add_argument("--fuzz", type=int, default=20, help="number of random scenarios")
    ap.add_argument("--fuzz-start", type=int, default=0, help="first random seed")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--tmux-conf", default=os.path.join(HERE, "tmux.conf"))
    args = ap.parse_args()

    names = [
        n
        for n in scenarios.all_scenarios(args.fuzz, args.fuzz_start)
        if not args.only or re.search(args.only, n)
    ]
    jobs = [
        (layer, name, args.fuzz, args.fuzz_start, args.out, args.tmux_conf)
        for layer in args.layers.split(",")
        for name in names
    ]
    failed = []
    with concurrent.futures.ProcessPoolExecutor(args.jobs) as pool:
        for name, res, secs in pool.map(run_job, jobs):
            print(f"{name}: {res} ({secs:.1f}s)", flush=True)
            if res.startswith("ERROR"):
                failed.append(name)
    if failed:
        print("harness errors:", *failed, sep="\n  ")
        sys.exit(1)


if __name__ == "__main__":
    main()
