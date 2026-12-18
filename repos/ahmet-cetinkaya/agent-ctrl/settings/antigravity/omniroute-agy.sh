#!/usr/bin/env bash
# Start Antigravity CLI against the OmniRoute gateway instead of Google sign-in.
# agent-ctrl apply fills the ${...} values from .env when it copies this file to
# ~/.gemini/omniroute-agy.sh; run that copy, not this source.
export AGY_LLM_GATEWAY_URL="${OMNIROUTE_BASE_URL}"
export AGY_LLM_GATEWAY_API_KEY="${OMNIROUTE_AUTH_TOKEN}"
export AGY_LLM_GATEWAY_WIRE_PROTOCOL="openai"
# Antigravity's own Gemini models from the OmniRoute account pool. Only the models that answered
# a live request are listed: the pool's agy/gemini-4-hydrogen-{low,medium,high,xhigh} and
# -tiered-* entries return 404 (not in the live catalog). Re-test them when the pool changes.
export AGY_LLM_GATEWAY_MODELS="agy/gemini-4-hydrogen-sonar,agy/gemini-3.8-flash-tiered,agy/gemini-3-flash,agy/gemini-3.5-flash-lite,agy/gemini-3.1-flash-lite"
exec agy --model agy/gemini-4-hydrogen-sonar "$@"
