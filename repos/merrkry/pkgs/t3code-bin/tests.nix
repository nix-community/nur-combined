{
  lib,
  runCommand,
  bash,
  coreutils,
  python3,
  t3code,
}:

{
  electron = runCommand "t3code-desktop-electron-smoke" { } ''
    export HOME="$TMPDIR"
    dist=${t3code.desktop.unwrapped}/libexec/t3code
    # Include NUL-terminated library names even when packed next to other
    # data (e.g. libpipewire). dlopen dependencies need not be in DT_NEEDED.
    LC_ALL=C grep -aoP 'lib[\w+.-]+?\.so(?:\.\d+)*\.?(?=\x00)' "$dist/t3code" | sort -u > libraries
    test -s libraries

    # Electron looks for its app beside the real executable. Run a small
    # probe in place of T3's app.asar without changing the binary's RUNPATH.
    cp "$dist/t3code" .
    ln -s "$dist"/*.bin "$dist"/*.pak "$dist"/icudtl.dat "$dist"/locales .
    mkdir -p resources/app
    echo '{"name":"electron-smoke","main":"index.js"}' > resources/app/package.json
    cp ${./electron-smoke.cjs} resources/app/index.js
    timeout 30s ./t3code --no-sandbox --disable-gpu --ozone-platform=headless
    test -s "$out"
  '';

  pty = runCommand "t3code-desktop-pty-smoke" { } ''
    ${coreutils}/bin/timeout 60s env ELECTRON_RUN_AS_NODE=1 \
      ${lib.getExe t3code.desktop} -e '
        const assert = require("node:assert/strict");
        const pty = require("${t3code.desktop.unwrapped}/libexec/t3code/resources/app.asar.unpacked/node_modules/node-pty");
        const deadline = setTimeout(() => { throw new Error("PTY did not exit"); }, 30000);
        const terminal = pty.spawn("${lib.getExe bash}", [
          "--noprofile", "--norc", "-c", "printf pty-ok",
        ], { env: process.env });
        let output = "";
        terminal.onData((data) => { output += data; });
        terminal.onExit(({ exitCode }) => {
          clearTimeout(deadline);
          assert.equal(exitCode, 0);
          assert.equal(output, "pty-ok");
        });
      '
    touch "$out"
  '';

  web = runCommand "t3code-web-startup-smoke" { T3CODE_TELEMETRY_ENABLED = "false"; } ''
    # The build's default HOME is not writable; the server needs a data directory.
    export HOME="$TMPDIR"
    export T3CODE_HOME="$HOME/.t3"
    ${python3}/bin/python ${./web-smoke.py} ${lib.getExe t3code}
    touch "$out"
  '';
}
