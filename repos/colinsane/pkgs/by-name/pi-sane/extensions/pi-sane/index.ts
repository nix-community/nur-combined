import type {
  AgentMessage, // = Message | CustomAgentMessages
} from "@earendil-works/pi-agent-core";

import type {
  BranchSummaryEntry,
  CompactionEntry,
  ContextEditEntry,
  CustomEntry,
  CustomMessageEntry,
  ExtensionAPI,
  ExtensionCommandContext,
  ModelChangeEntry,
  SessionEntry, // = SessionMessageEntry | ThinkingLevelChangeEntry | ModelChangeEntry | UsageEntry | CompactionEntry | BranchSummaryEntry | CustomEntry | CustomMessageEntry | ContextEditEntry | LabelEntry | SessionInfoEntry
  SessionInfoEntry,
  SessionMessageEntry,
  ThinkingLevelChangeEntry,
} from "@earendil-works/pi-coding-agent";

// XXX upstream doesn't export these type names, even as their data appears in the API
import type {
  BashExecutionMessage,
  BranchSummaryMessage,
  CompactionSummaryMessage,
  CustomMessage,
} from "@earendil-works/pi-coding-agent/core/messages.ts";

// XXX upstream doesn't export these type names, even as their data appears in the API
import type {
  LabelEntry,
  UsageEntry,
} from "@earendil-works/pi-coding-agent/core/session-manager.ts";

import type {
  AssistantMessage,
  Message, // = SystemMessage | UserMessage | AssistantMessage | ToolResultMessage
  SystemMessage,
  ToolResultMessage,
  UserMessage,
} from "@earendil-works/pi-ai";

// "system" means meaningful context injected by neither the user nor the assistant
// (compaction, or content injected by an extension).
// system prompt changes are not included, because they're generally re-generated as needed.
type Provenance = "assistant" | "user" | "system";

function contextProvenance(entry: SessionEntry): Provenance | undefined {
  // the various `SessionEntry` implementations are found in <repo:earendil-works/pi:packages/coding-agent/src/core/session-manager.ts>
  switch (entry.type) {
    case "branch_summary":
      {
        const _: BranchSummaryEntry = entry;
      }
      return undefined; // i think?
    case "compaction":
      {
        const _: CompactionEntry = entry;
      }
      return "system";
    case "context_edit":
      {
        const _: ContextEditEntry = entry;
      }
      return "system";
    case "custom":
      // "Does NOT participate in LLM context (ignored by buildSessionContext)."
      {
        const _: CustomEntry = entry;
      }
      return undefined;
    case "custom_message":
      // "Unlike CustomEntry, this DOES participate in LLM context."
      {
        const _: CustomMessageEntry = entry;
      }
      return "system";
    case "label":
      // "Label entry for user-defined bookmarks/markers on entries."
      {
        const _: LabelEntry = entry;
      }
      return undefined;
    case "message": {
      {
        const _: SessionMessageEntry = entry;
      }
      const message: AgentMessage = entry.message;
      const role = message.role;
      // the various `AgentMessage` implementations are found in:
      // - <repo:earendil-works/pi:packages/ai/src/types.ts>
      //   - assistant: AssistantMessage
      //   - system: SystemMessage
      //   - user: UserMessage
      // - <repo:earendil-works/pi:packages/coding-agent/src/core/messages.ts> adds to CustomAgentMessages:
      //   - bashExecution: BashExecutionMessage
      //   - branchSummary: BranchSummaryMessage
      //   - compactionSummary: CompactionSummaryMessage
      //   - custom: CustomMessage
      switch (role) {
        case "assistant":
          {
            const _: AssistantMessage = message;
          }
          return "assistant";
        case "bashExecution":
          {
            const _: BashExecutionMessage = message;
          }
          if (message.excludeFromContext) {
            // it's a `!! ...` command.
            return undefined;
          }
          return "user";
        case "branchSummary":
          {
            const _: BranchSummaryMessage = message;
          }
          return undefined;
        case "compactionSummary":
          {
            const _: CompactionSummaryMessage = message;
          }
          return undefined;
        case "custom":
          // "Created when an extension sends a context message."
          {
            const _: CustomMessage = message;
          }
          // TODO: consult `message.customType` and warn if we don't recognize it.
          return "system";
        case "system":
          // represents a prompt change; i think these are reconstructed as-needed, so ignore them.
          {
            const _: SystemMessage = message;
          }
          return undefined;
        case "toolResult":
          {
            const _: ToolResultMessage = message;
          }
          return "assistant";
        case "user":
          {
            const _: UserMessage = message;
          }
          return "user";
        default: {
          const unexpected: never = role;
          throw new Error(
            `Unhandled message role: ${JSON.stringify(unexpected)}`,
          );
        }
      }
    }
    case "model_change":
      {
        const _: ModelChangeEntry = entry;
      }
      return undefined;
    case "session_info":
      {
        const _: SessionInfoEntry = entry;
      }
      // "Session metadata entry (e.g., user-defined display name)."
      return undefined;
    case "thinking_level_change":
      {
        const _: ThinkingLevelChangeEntry = entry;
      }
      return undefined;
    case "usage":
      {
        const _: UsageEntry = entry;
      }
      return undefined;
    default: {
      // unhandled type: force a tsc error and a runtime error.
      const unexpected: never = entry;
      throw new Error(`Unhandled session entry: ${JSON.stringify(unexpected)}`);
    }
  }
}

export default function (pi: ExtensionAPI) {
  pi.registerCommand("reset", {
    description: "Start a new session but preserve the selected model",
    handler: async (
      _args: string,
      ctx: ExtensionCommandContext,
    ): Promise<void> => {
      const firstEntry = ctx.sessionManager.getEntries()[0];
      if (!firstEntry) {
        return;
      }

      // ctx.newSession() would reset the selected model;
      // rewinding to the earliest entry preserves the model, but resets the context of the session instead.
      // N.B.: this still leaves the other conversation entries reachable via `/tree`.
      // TODO: delete any other entries, so that `/tree` is clean.
      await ctx.navigateTree(firstEntry.id);
      ctx.ui.setEditorText("");
    },
  });

  pi.registerCommand("prev", {
    description: "Rewind to the previous role change (user <-> assistant)",
    handler: async (
      _args: string,
      ctx: ExtensionCommandContext,
    ): Promise<void> => {
      const branch = ctx.sessionManager.getBranch();
      // note the typical session structure:
      // - [model: llama-cpp/my-model-name]
      // - [thinking: off]
      // - [bash]: echo i did a tool call before typing my first message
      // - [bash]: echo actually i did two
      // - [system]
      // - user: this is my first message
      // - assistant: this is the first response
      // - [get_goal: {}]
      // - assistant: no active goal to report
      // - user: i'm going to interrupt your response
      // - assistant: (aborted
      //
      // entry ordering semantics:
      // - `[system]` messages are generally not ordered meaningfully in the branch view.
      //   in the above example, the model saw system prompt + tools -> model info -> cwd -> codemode instructions -> bash calls -> user message.
      // - queued messages appear in the branch at the time they were **delivered**.
      // - user bash commands appear in the branch at the time they were **delivered**
      //   (`sleep 10 && echo "hello"`, then send a user message. the command appears after assistant ends its turn).
      //
      // further, `ctx.navigateTo(this_is_my_first_message.id)` gives a branch **without** any entry for the user message;
      // but `ctx.navigateTo(this_is_the_first_response.id)` gives a branch **with** the assistant message,
      // and `ctx.navigateTo(get_goal.id)` gives a branch **with** the get_goal result.
      //
      // the effect is:
      // (1) the branch tip (i.e. what `branch.findLast((entry) => true)` reports) will never be a user message.
      // (2) the branch tip **may** be a `system` message.
      // (3) "toolResult" message types may be interleaved between "assistant" message types.
      const leafEntry = branch.findLast(
        (entry) => contextProvenance(entry) !== undefined,
      );

      var targetEntry: SessionEntry | undefined = undefined;
      if (leafEntry) {
        const leafProvenance = contextProvenance(leafEntry);
        // Rewind to the latest entry whose provenance differs from the leaf message's provenance.
        targetEntry = branch.findLast((entry) => {
          const provenance = contextProvenance(entry);
          return provenance !== undefined && provenance !== leafProvenance;
        });
      }

      if (targetEntry === undefined) {
        // no earlier entry to rewind to. let's rewind to the branch start then;
        // 90% of the time this is a no-op.
        targetEntry = branch[0];
      }

      if (targetEntry !== undefined) {
        await ctx.navigateTree(targetEntry.id);
      }
    },
  });
}
