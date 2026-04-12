# Pi-Mono SDK Integration Notes

## Core Concepts Mapping

### AgentSession → Moqui Pi Session

| Pi-Mono Concept | Moqi Implementation |
|-----------------|---------------------|
| `AgentSession` object | `PiSession` entity + GroovyShell context |
| `sessionManager` | Service methods for session CRUD operations |
| `messages` array | `PiSessionEntry` table (parent-child linked list) |
| `subscribe()` events | Moqui Notification system / ECA triggers |

### Session Lifecycle

```typescript
// Pi-Mono SDK pattern
const { session } = await createAgentSession({
  sessionManager: SessionManager.create(cwd),
});

session.subscribe((event) => {
  if (event.type === "message_end") {
    // Message complete - could trigger ECA for audit logging
  }
});

await session.prompt("What files are here?");
```

**Moqui Equivalent:**
```groovy
// Create session via service
def sessionId = piSessionService.createSession(userId, modelConfig)

// Subscribe to events via notification
dispatcher.getEventPublisher().subscribe("pi.session.message", { event ->
  // Audit log or compaction trigger logic
})

// Execute prompt via tool call
def result = moquiCtx.service("mcp#executePrompt", [sessionId: sessionId, text: "What files are here?"])
```

## Extension API Usage Patterns

### Tool Registration

The SDK's `pi.registerTool()` method is the primary way to expose Moqui capabilities to agents:

```typescript
import { Type } from "@sinclair/typebox";

pi.registerTool({
  name: "moqui_screen_browse",
  label: "Moqui Screen Browse",
  description: "Browse a Moqui screen and return structured output (MARIA format)",
  promptSnippet: "Navigate screens to find products, orders, customers",
  parameters: Type.Object({
    path: Type.String({ description: "Screen path like /Catalog/Product/FindProduct" }),
    renderMode: Type.Optional(Type.Enum(["aria", "compact", "mcp"])),
    parameters: Type.Optional(Type.Object({})),
  }),
  async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
    // Call Moqui service to render screen
    const result = await moquiService.renderScreen(params);
    return { content: [{ type: "text", text: JSON.stringify(result) }] };
  }
});
```

**Key Points:**
- `promptSnippet` adds tool to system prompt's "Available tools" section
- `promptGuidelines` can add usage tips when tool is active
- Tool parameters use TypeBox schema for validation

### Event Interception (SECA Pattern)

Pi-Mono extensions use `tool_call` events for permission gates:

```typescript
pi.on("tool_call", async (event, ctx) => {
  if (event.toolName === "moqui_screen_action") {
    // Check user role before allowing action execution
    const hasPermission = await checkRolePermission(ctx.user, event.input.path);
    
    if (!hasPermission) {
      return { block: true, reason: "Insufficient permissions for this screen" };
    }
  }
});
```

**Moqui Equivalent via SECA:**
The same permission gating can be achieved through Moqui's native SECA framework without custom extension code:

```xml
<seca name="screenActionPermissionGate">
  <trigger type="before">
    <condition>service.name == "mcp#executeScreenAction"</condition>
    <action>checkArtifactPermission(user, screenPath)</action>
  </trigger>
</seca>
```

### State Management Across Sessions

Extensions persist state in `tool_result.details` for session reconstruction:

```typescript
// Extension tracks conversation state
let items: string[] = [];

pi.on("session_start", async (_event, ctx) => {
  // Reconstruct from previous tool results
  for (const entry of ctx.sessionManager.getBranch()) {
    if (entry.type === "message" && entry.message.role === "toolResult") {
      items = entry.message.details?.items ?? [];
    }
  }
});

pi.registerTool({
  // ...
  async execute() {
    items.push("new item");
    return { 
      content: [{ type: "text", text: "Added" }],
      details: { items: [...items] }  // Persist for reconstruction
    };
  }
});
```

**Moqui Equivalent:**
State is persisted in `PiConfig` or custom entities rather than tool result details:

```groovy
// Service saves state to PiConfig entity
piConfigService.setValue("conversation.state", JSON.serialize(items))

// Restore on session start
def items = JSON.parse(piConfigService.getValue("conversation.state") ?: "[]")
```

## Model Configuration via SDK

The SDK's `ModelRegistry` and `AuthStorage` can be integrated:

```typescript
import { AuthStorage, ModelRegistry } from "@mariozechner/pi-coding-agent";

// Create with custom auth storage location (Moqui runtime directory)
const authStorage = AuthStorage.create("/moqui/runtime/.pi/auth.json");
const modelRegistry = ModelRegistry.create(authStorage);

// Use in session creation
const { session } = await createAgentSession({
  authStorage,
  modelRegistry,
});
```

**Moqui Integration:**
Model configuration stored in `PiConfig` entity:

| Key | Value | Description |
|-----|-------|-------------|
| `model.provider` | `anthropic` | LLM provider |
| `model.id` | `claude-sonnet-4-5` | Model identifier |
| `auth.api_key.anthropic` | `sk-...` | API key (can be env var) |

## Session Tree Navigation

Pi-Mono uses tree structure with branching:

```typescript
// Navigate to earlier entry and branch
const result = await session.navigateTree("entry-id-123", {
  summarize: true,
  customInstructions: "Focus on error handling changes"
});
```

**Moqui Implementation:**
`PiSessionEntry` table with `parentId`:

| Column | Type | Description |
|--------|------|-------------|
| `entryId` | String (PK) | Unique entry identifier |
| `sessionId` | String (FK) | Parent session reference |
| `parentId` | String | Previous entry in conversation tree |
| `role` | Enum | `user`, `assistant`, `toolResult` |
| `content` | LongText | Message content or tool result |
| `timestamp` | DateTime | When entry was created |

Branching creates new leaf with same `sessionId`, different path via `parentId`.

## Recommendations for Moqui Pi Extension

1. **Use SDK's TypeBox for Parameter Validation**
   - Leverage built-in schema validation rather than custom parsing
   - Provides clear error messages when parameters are incorrect

2. **Leverage Event Bus for Cross-Extension Communication**
   ```typescript
   pi.events.on("moqui.screen.executed", (data) => {
     // Another extension can react to screen execution events
   });
   ```

3. **Use `ctx.signal` for Cancellation-Safe Operations**
   ```typescript
   async execute(_toolCallId, params, signal, _onUpdate, ctx) {
     const response = await fetch("...", { signal: ctx.signal });
     // Automatically cancelled if agent stops waiting
   }
   ```

4. **Consider `withFileMutationQueue()` for File Operations**
   - If implementing file-based tools, use the queue to prevent race conditions
   - Ensures sequential write operations per file path

---

*Related: [sdk.md](../../../pi-mono/packages/coding-agent/binaries/linux-x64/docs/sdk.md), [extensions.md](../../../pi-mono/packages/coding-agent/binaries/linux-x64/docs/extensions.md)*
