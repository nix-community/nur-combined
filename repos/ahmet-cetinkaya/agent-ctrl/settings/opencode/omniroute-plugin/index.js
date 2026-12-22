// Publishes every OmniRoute chat model into OpenCode.
const PROVIDER_ID = "omniroute";
// OpenCode rejects the whole model list when one model has no limit.
const DEFAULT_CONTEXT_TOKENS = 128_000;
const DEFAULT_OUTPUT_TOKENS = 8_192;
const FETCH_TIMEOUT_MS = 10_000;

async function storedApiKey(ctx) {
  const connection = await ctx.integration.connection.active(PROVIDER_ID);
  const credential = connection && (await ctx.integration.connection.resolve(connection));
  return credential?.type === "key" ? credential.key : process.env.OMNIROUTE_API_KEY;
}

async function fetchModels(baseURL, apiKey) {
  const response = await fetch(`${baseURL}/models`, {
    headers: { Authorization: `Bearer ${apiKey}` },
    signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
  });
  if (!response.ok) throw new Error(`OmniRoute /models returned ${response.status}`);
  const { data } = await response.json();
  return data.filter((model) => !model.type || model.type === "chat");
}

function toModelInfo(model) {
  return {
    id: model.id,
    modelID: model.id,
    providerID: PROVIDER_ID,
    name: model.id,
    package: "@opencode/ai/providers/openai-compatible",
    capabilities: {
      tools: model.capabilities?.tool_calling ?? true,
      input: model.input_modalities ?? ["text"],
      output: model.output_modalities ?? ["text"],
    },
    variants: [],
    time: { released: 0 },
    cost: [],
    status: "active",
    enabled: true,
    limit: {
      context: model.context_length || DEFAULT_CONTEXT_TOKENS,
      output: model.max_output_tokens || DEFAULT_OUTPUT_TOKENS,
    },
  };
}

export default {
  id: "local.omniroute",
  async setup(ctx) {
    const { baseURL } = ctx.options;
    await ctx.integration.transform((draft) => {
      draft.update(PROVIDER_ID, (integration) => {
        integration.name = "OmniRoute";
      });
      draft.method.update({ integrationID: PROVIDER_ID, method: { type: "key", label: "API key" } });
    });

    const apiKey = await storedApiKey(ctx);
    if (!apiKey) return console.warn("[omniroute] no API key: run `opencode auth` and pick OmniRoute");

    // ponytail: the list loads once per server start; add a timed reload if new models must appear live.
    const models = (await fetchModels(baseURL, apiKey)).map(toModelInfo);
    await ctx.provider.transform((editor) => {
      editor.add({
        info: {
          id: PROVIDER_ID,
          name: "OmniRoute",
          activation: "enabled",
          package: "@opencode/ai/providers/openai-compatible",
          settings: { baseURL, apiKey },
          integrationID: PROVIDER_ID,
        },
        models,
      });
    });
  },
};
