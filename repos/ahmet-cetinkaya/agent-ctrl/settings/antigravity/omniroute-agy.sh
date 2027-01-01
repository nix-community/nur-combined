#!/usr/bin/env bash
# Start Antigravity CLI against the OmniRoute gateway instead of Google sign-in.
# agent-ctrl apply fills the ${...} values from .env when it copies this file to
# ~/.gemini/omniroute-agy.sh; run that copy, not this source.
# agy takes a plain http gateway only on loopback, so this script serves one on a free port of
# 127.0.0.1 for as long as agy runs and forwards it to the gateway.
# agent-ctrl fills dollar-brace names in this file from .env, so the node code uses none.
export AGY_LLM_GATEWAY_URL="${OMNIROUTE_BASE_URL}"
export AGY_LLM_GATEWAY_API_KEY="${OMNIROUTE_AUTH_TOKEN}"
export AGY_LLM_GATEWAY_WIRE_PROTOCOL="openai"
# Antigravity's own Gemini models from the OmniRoute account pool. Only the models that answered
# a live request are listed: the pool's agy/gemini-4-hydrogen-{low,medium,high,xhigh} and
# -tiered-* entries return 404 (not in the live catalog). Re-test them when the pool changes.
export AGY_LLM_GATEWAY_MODELS="agy/gemini-4-hydrogen-sonar,agy/gemini-3.8-flash-tiered,agy/gemini-3-flash,agy/gemini-3.5-flash-lite,agy/gemini-3.1-flash-lite"
exec node -e '
const http = require("node:http");
const https = require("node:https");
const { spawn } = require("node:child_process");

const fail = (message, code) => {
  console.error("agy: " + message);
  process.exit(code);
};

let gateway;
try {
  gateway = new URL(process.env.AGY_LLM_GATEWAY_URL);
} catch {
  fail("the gateway URL is not valid; run agent-ctrl apply antigravity", 1);
}
const transport = gateway.protocol === "https:" ? https : http;
const unreachable = (error) =>
  "OmniRoute gateway " + gateway.origin + " is not reachable (" + (error.code || error.message) + ")";

const forward = (request, response) => {
  if (request.headers.host !== "127.0.0.1:" + server.address().port) {
    response.writeHead(403).end();
    return;
  }
  const upstream = transport.request(gateway.origin, {
    method: request.method,
    path: request.url,
    headers: { ...request.headers, host: gateway.host },
  });
  upstream.on("response", (answer) => {
    response.writeHead(answer.statusCode, answer.headers);
    response.flushHeaders();
    answer.pipe(response);
    answer.on("error", () => response.destroy());
  });
  upstream.on("error", (error) => {
    if (response.headersSent) response.destroy();
    else response.writeHead(502).end(unreachable(error));
  });
  response.on("close", () => upstream.destroy());
  request.pipe(upstream);
};
const server = http.createServer(forward);

const startAgy = () => {
  const url = "http://127.0.0.1:" + server.address().port + gateway.pathname.replace(/\/$/, "");
  const agy = spawn("agy", process.argv.slice(1), {
    stdio: "inherit",
    env: { ...process.env, AGY_LLM_GATEWAY_URL: url },
  });
  // The terminal sends these to agy too; agy decides what they mean.
  process.on("SIGINT", () => {});
  process.on("SIGQUIT", () => {});
  for (const signal of ["SIGTERM", "SIGHUP"]) process.on(signal, () => agy.kill(signal));
  agy.on("error", (error) => fail("cannot start agy (" + error.code + ")", 127));
  agy.on("exit", (code, signal) => {
    if (!signal) process.exit(code);
    process.removeAllListeners(signal);
    process.kill(process.pid, signal);
  });
};

const probe = transport.get(gateway, { timeout: 5000 }, (answer) => {
  answer.destroy();
  server.listen(0, "127.0.0.1", startAgy);
});
probe.on("timeout", () => probe.destroy(new Error("no answer in 5 s")));
probe.on("error", (error) => fail(unreachable(error) + "; agy-google uses the Google sign-in", 1));
' -- --model agy/gemini-4-hydrogen-sonar "$@"
