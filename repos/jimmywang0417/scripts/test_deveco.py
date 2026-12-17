#!/usr/bin/env python3
"""Local smoke test for the licensed Linux tools. --build downloads template dependencies."""

import argparse
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
from zipfile import ZipFile


def check_lsp(command, project, env):
    # A client without initializationOptions should be able to open a path
    # with spaces, negotiate capabilities, then shut down cleanly.
    with subprocess.Popen([command], cwd=project, env=env, stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE, start_new_session=True) as server:
        def send(**message):
            body = json.dumps({"jsonrpc": "2.0", **message}).encode()
            server.stdin.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
            server.stdin.flush()

        def result(request_id):
            while True:
                headers = {}
                while (line := server.stdout.readline()) != b"\r\n":
                    if not line:
                        raise RuntimeError("ArkTS LSP exited before replying")
                    name, value = line.split(b":", 1)
                    headers[name.lower()] = value.strip()
                response = json.loads(server.stdout.read(int(headers[b"content-length"])))
                if response.get("id") == request_id:
                    if "error" in response:
                        raise RuntimeError(response["error"])
                    return response["result"]

        def timeout(*_):
            raise TimeoutError("ArkTS LSP timed out")

        previous = signal.signal(signal.SIGALRM, timeout)
        signal.alarm(180)
        try:
            send(id=1, method="initialize", params={
                "processId": os.getpid(), "rootUri": project.as_uri(), "capabilities": {}
            })
            assert "capabilities" in result(1)
            send(method="initialized", params={})
            send(id=2, method="shutdown", params=None)
            assert result(2) is None
            send(method="exit")
            server.stdin.close()
            if server.wait() != 0:
                raise RuntimeError("ArkTS LSP exited with an error")
        finally:
            signal.alarm(0)
            signal.signal(signal.SIGALRM, previous)
            if server.poll() is None:
                os.killpg(server.pid, signal.SIGKILL)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", action="store_true", help="also build and verify an unsigned HAP")
    args = parser.parse_args()
    tools = {name: shutil.which(name) for name in ("devecocli", "hvigorw", "arkts-lsp")}
    if not all(tools.values()):
        parser.error("run inside nix shell .#deveco-cli .#deveco-command-line-tools")
    with tempfile.TemporaryDirectory() as tmp:
        home = Path(tmp).resolve()
        env = {"HOME": str(home), "PATH": "/usr/bin:/bin", "LANG": "C.UTF-8"}
        startup_files = (".bashrc", ".zshrc", ".profile")
        for rc in startup_files:
            (home / rc).write_text("# unchanged\n")
        subprocess.run([tools["devecocli"], "create", "--app-name", "Example"],
                       cwd=home, env=env, check=True, timeout=90)
        project = home / "Example"
        if args.build:
            try:
                run = subprocess.run([tools["devecocli"], "build"], cwd=project, env=env,
                                     stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                     text=True, timeout=600)
                print(run.stdout)
                run.check_returncode()
                assert "execvp failed" not in run.stdout and "Installing pnpm" not in run.stdout
                assert not (home / ".hvigor/wrapper/tools").exists()
                hap, = (project / "entry/build").rglob("*.hap")
                with ZipFile(hap) as archive:
                    assert archive.testzip() is None
                    for entry in ("module.json", "ets/modules.abc"):
                        assert archive.getinfo(entry).file_size > 0
                print(f"{hap.name} OK")
            finally:
                stop = subprocess.run([tools["hvigorw"], "--stop-daemon"], cwd=project, env=env,
                                      stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                      text=True, timeout=60)
                print(stop.stdout)
                stop.check_returncode()
                assert "command not found" not in stop.stdout
        project = project.rename(home / "My App")
        check_lsp(tools["arkts-lsp"], project, env)
        for rc in startup_files:
            assert (home / rc).read_text() == "# unchanged\n"
        assert not (home / "Library/Huawei").exists()
        print("ArkTS LSP and shell configuration OK")


if __name__ == "__main__":
    main()
