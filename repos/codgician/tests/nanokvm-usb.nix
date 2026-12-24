{
  runCommand,
  writeText,
  nodejs,
  xvfb-run,
  nanokvm-usb,
}:

let
  # Reads the running window over the DevTools protocol.
  probe = writeText "nanokvm-usb-probe.mjs" ''
    import assert from "node:assert/strict";
    import { setTimeout as sleep } from "node:timers/promises";

    async function page() {
      for (let i = 0; i < 60; i++) {
        const targets = await fetch("http://127.0.0.1:9222/json")
          .then((r) => r.json())
          .catch(() => []);
        const found = targets.find((t) => t.type === "page" && t.title === "NanoKVM-USB");
        if (found) return found;
        await sleep(1000);
      }
      throw new Error("the main window never opened");
    }

    const socket = new WebSocket((await page()).webSocketDebuggerUrl);
    await new Promise((resolve, reject) => {
      socket.onopen = resolve;
      socket.onerror = reject;
    });

    async function evaluate(expression) {
      const reply = new Promise((resolve) => {
        socket.onmessage = (event) => resolve(JSON.parse(event.data).result);
      });
      socket.send(
        JSON.stringify({
          id: 1,
          method: "Runtime.evaluate",
          params: { expression, awaitPromise: true, returnByValue: true },
        }),
      );
      const { result, exceptionDetails } = await reply;
      assert.equal(exceptionDetails, undefined, JSON.stringify(exceptionDetails));
      return result.value;
    }

    assert.equal(await evaluate("window.api.getAppVersion()"), process.argv[2]);
    // Goes through the native serialport addon and udevadm.
    assert.ok(Array.isArray(await evaluate("window.api.serial.list()")));

    let text = "";
    for (let i = 0; i < 30 && !text; i++) {
      text = await evaluate("document.body.innerText.trim()");
      if (!text) await sleep(1000);
    }
    assert.notEqual(text, "", "the window stayed blank");
    console.log(text);
    process.exit(0);
  '';
in
runCommand "nanokvm-usb-test"
  {
    nativeBuildInputs = [
      nanokvm-usb
      nodejs
      xvfb-run
    ];
  }
  ''
    export HOME=$TMPDIR
    # Chromium cannot create its own sandbox inside the build sandbox.
    xvfb-run -a nanokvm-usb --no-sandbox --disable-gpu --remote-debugging-port=9222 &
    node ${probe} ${nanokvm-usb.version}
    touch $out
  ''
