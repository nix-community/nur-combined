package module

options: {}

// The llama.cpp router (nix/nodes/whiterun/llama.nix) listens on 0.0.0.0:
// loopback on whiterun itself, tailnet MagicDNS from anywhere else on the
// tailnet. The port is networking.ports.llama-cpp, derived from the key
// "llama-cpp" (nix/nodes/bootstrap/port-alloc.nix).
#router: {
	if runtime.hostname == "whiterun" {
		url: "http://127.0.0.1:38286/v1"
	}
	if runtime.hostname != "whiterun" {
		url: "http://whiterun:38286/v1"
	}
}

// The Strata server (nix/nodes/whiterun/strata.nix) listens on 0.0.0.0:
// loopback on whiterun itself, tailnet MagicDNS from anywhere else on the
// tailnet. The port is networking.ports.strata, derived from the key
// "strata" (nix/nodes/bootstrap/port-alloc.nix).
#strata: {
	if runtime.hostname == "whiterun" {
		url: "http://127.0.0.1:30489/v1"
	}
	if runtime.hostname != "whiterun" {
		url: "http://whiterun:30489/v1"
	}
}

file: home: {
		".config/opencode/opencode.json": {
			type: "json"
			values: {
				"$schema": "https://opencode.ai/config.json"
				theme:     "modot"
				model: "opencode/deepseek-v4.1-flash-free"
				plugin: ["opencode-gemini-auth"]
				// V2 plugin: pulls the aperture model list at runtime (see plugins/).
				plugins: ["./plugins/aperture-models"]
				// Browse: drives the real browser (your tabs/logins) through the
				// Chromium extension. Runs via bunx (modot lazy tool `bun`) so there
				// is no global install and a fresh machine only needs `modot home apply`.
				// Bump the version here; `--bun` makes bun run the Node launcher.
				mcp: {
					servers: {
						browse: {
							type: "local"
							command: [
								"\(runtime.home)/.local/share/modot/shim/lazy/bun",
								"--bun",
								"x",
								"@opencode/browse@0.1.1",
								"mcp",
							]
							environment: {
								OPENCODE_BROWSER_AUTO_UPDATE: "off"
							}
						}
						// Reverse engineering engine. The binaries come from the modot
						// lazy tool zword; the store is separate from the import root.
						zword: {
							type: "local"
							command: [
								"\(runtime.home)/.local/share/modot/shim/lazy/zword-mcp",
								"--store",
								"\(runtime.home)/WORKSPACE/ZWORD/store",
								"--import-root",
								"\(runtime.home)/WORKSPACE/ZWORD/samples",
								"--tools",
								"compact",
							]
						}
						// Streamable HTTP MCP endpoint exposed by the Aperture gateway.
						aperture: {
							type: "remote"
							url:  "https://ai.stargazer-shark.ts.net/v1/mcp"
						}
					}
				}
				provider: {
					aperture: {
						npm:  "@ai-sdk/openai-compatible"
						name: "Aperture"
						options: {baseURL: "https://ai.stargazer-shark.ts.net/v1"}
						models: {
							// Only aperture-only models here: the whiterun-local ones come
							// from the providers.whiterun entry below; the plugin drops
							// the whiterun group so the local provider wins.
							//
							// deepseek_coding_flash is an alias aperture serves but does not
							// advertise in /v1/models, so the plugin keeps this hand-written
							// entry as-is. Without limit.context OpenCode falls back to the
							// 200k default and auto-compacts around 170k (15% buffer).
							for _, model in ["deepseek-v4.1-flash-1017", "deepseek_coding_flash"] {
								"\(model)": {
									name: model
									limit: {
										context: 1048576
										output:  32000
									}
								}
							}
						}
						
					}
				}
				// V2 native provider: straight to the llama.cpp router on whiterun,
				// bypassing aperture for the models it serves.
				providers: {
					whiterun: {
						name:    "Whiterun (llama.cpp)"
						package: "@opencode/ai/providers/openai-compatible"
						settings: baseURL: #router.url
						// Context sizes and modalities mirror the presets in
						// nix/nodes/whiterun/llama.nix; keep them in sync.
						models: {
							for id, m in {
								"qwen3.5-9b": {
									ctx:       131072
									input:     ["text", "image"]
									reasoning: false
								}
								"cyber-tiel-coder-35b": {
									ctx:       131072
									input:     ["text", "image"]
									reasoning: false
								}
								"qwen4-35b-a3b": {
									ctx:       262144
									input:     ["text", "image"]
									reasoning: true
								}
								"bonsai-2-27b": {
									ctx:       262144
									input:     ["text"]
									reasoning: false
								}
							} {
								"\(id)": {
									name: id
									capabilities: {
										tools: true
										input:  m.input
										output: ["text"]
										if m.reasoning {
											reasoning: supported: true
										}
									}
									limit: {
										context: m.ctx
										output:  32000
									}
								}
							}
						}
					}
					// V2 native provider: the Strata server on whiterun, serving
					// Qwen4-35B-A3B GSQ-RCO-IQ2_S with 262K context.
					strata: {
						name:    "Whiterun (Strata)"
						package: "@opencode/ai/providers/openai-compatible"
						settings: baseURL: #strata.url
						models: {
							"qwen4-35b-a3b-gsq-rco-iq2_s": {
								name: "qwen4-35b-a3b-gsq-rco-iq2_s"
								capabilities: {
									tools: true
									input:  ["text"]
									output: ["text"]
									reasoning: supported: true
								}
								limit: {
									context: 262144
									output:  32000
								}
							}
						}
					}
				}
			}
		}
		".config/opencode/plugins/aperture-models/index.ts": {
			type: "text"
			values: {
				content: """
					// Pulls the live model inventory from the aperture gateway into the `aperture`
					// provider, so new models show up in /models without editing config.
					//
					// OpenCode discovers models automatically only for Ollama, LM Studio, vLLM and
					// Azure. A generic OpenAI-compatible gateway needs a provider transform, which
					// is what this plugin registers. It refreshes on a timer and keeps models that
					// are configured by hand, because some aliases are served but not advertised.
					//
					// Aperture mirrors catalog metadata for models a local machine also serves,
					// with catalog limits instead of the real ones. The `whiterun` group is
					// served by the directly-configured whiterun provider, so its aperture
					// mirror entries are dropped and the local provider wins.
					import { Model, Plugin, Provider } from "@opencode/plugin"

					type ApertureRates = {
					  input?: string
					  output?: string
					  input_cache_read?: string
					  input_cache_write?: string
					}

					type ApertureModel = {
					  id: string
					  display_name?: string
					  context_window_tokens?: number
					  max_output_tokens?: number
					  supported_endpoints?: string[]
					  metadata?: { provider?: { id?: string } }
					  pricing?: ApertureRates & { tiers?: { above_input_tokens: number; rates: ApertureRates }[] }
					}

					const DEFAULTS = {
					  provider: "aperture",
					  baseURL: "https://ai.stargazer-shark.ts.net/v1",
					  refreshSeconds: 300,
					  // aperture advertises the catalog max (262144 for qwen4-35b-a3b) even where the
					  // route rejects anything above 64000, so clamp what OpenCode asks for.
					  maxOutputTokens: 32000,
					  // Optional allowlist of aperture provider groups (metadata.provider.id).
					  groups: [] as string[],
					}

					// aperture prices are USD per token; OpenCode stores USD per million tokens.
					const money = (value: string | undefined) => {
					  if (value === undefined) return 0
					  const n = Number(value)
					  return Number.isFinite(n) ? Math.round(n * 1e6 * 1e6) / 1e6 : 0
					}

					export default Plugin.define({
					  id: "aperture.models",
					  async setup(ctx) {
					    const options = { ...DEFAULTS, ...(ctx.options ?? {}) } as typeof DEFAULTS
					    const providerID = Provider.ID.make(options.provider)
					    const base = options.baseURL.endsWith("/") ? options.baseURL : options.baseURL + "/"
					    const url = new URL("models", base).toString()

					    const toModel = (m: ApertureModel) => {
					      const source = Model.Info.default(providerID, Model.ID.make(m.id))
					      const pricing = m.pricing
					      return {
					        ...source,
					        name: m.display_name ?? m.id,
					        limit: {
					          context: m.context_window_tokens ?? source.limit.context,
					          output: Math.min(m.max_output_tokens ?? source.limit.output, options.maxOutputTokens),
					        },
					        cost: [
					          {
					            input: money(pricing?.input),
					            output: money(pricing?.output),
					            cache: { read: money(pricing?.input_cache_read), write: money(pricing?.input_cache_write) },
					          },
					          ...(pricing?.tiers ?? []).map((tier) => ({
					            tier: { type: "context" as const, size: tier.above_input_tokens },
					            input: money(tier.rates?.input),
					            output: money(tier.rates?.output),
					            cache: { read: money(tier.rates?.input_cache_read), write: money(tier.rates?.input_cache_write) },
					          })),
					        ],
					      }
					    }

					    const fetchModels = async () => {
					      const response = await fetch(url, { signal: AbortSignal.timeout(30_000) })
					      if (!response.ok) throw new Error(`${url} -> HTTP ${response.status}`)
					      const body = (await response.json()) as { data: ApertureModel[] }
					      const groups = new Set(options.groups)
					      // The whiterun group is served by the whiterun provider configured in
					      // opencode.json; its aperture mirror would carry catalog limits, so drop
					      // it and let the local entry win.
					      const local = new Set(["whiterun"])
					      const selected = body.data
					        .filter((m) => m.supported_endpoints?.includes("/v1/chat/completions"))
					        // Groups served by a directly-configured local provider: the mirror
					        // entry would carry catalog limits, so drop it and let the local win.
					        .filter((m) => !local.has(m.metadata?.provider?.id ?? ""))
					        .filter((m) => groups.size === 0 || groups.has(m.metadata?.provider?.id ?? ""))

					      return selected.map(toModel)
					    }

					    let discovered = await fetchModels()

					    await ctx.provider.transform((editor) => {
					      const current = editor.get(providerID)
					      if (!current) {
					        editor.add({
					          info: {
					            ...Provider.Info.empty(providerID),
					            name: "Aperture",
					            activation: "enabled",
					            package: "@opencode/ai/providers/openai-compatible",
					            settings: { baseURL: options.baseURL } as never,
					          },
					          models: discovered,
					        })
					        return
					      }
					      const discoveredIDs = new Set(discovered.map((m) => m.id as string))
					      const configured = [...current.models.values()].filter((m) => !discoveredIDs.has(m.id as string))
					      editor.models.set(providerID, [...configured, ...discovered])
					    })

					    const timer = setInterval(() => {
					      void (async () => {
					        try {
					          discovered = await fetchModels()
					          await ctx.provider.reload()
					        } catch (error) {
					          console.error(`[aperture.models] refresh failed: ${error}`)
					        }
					      })()
					    }, options.refreshSeconds * 1000)

					    return () => clearInterval(timer)
					  },
					})
					""" + "\n"
			}
		}
	}
