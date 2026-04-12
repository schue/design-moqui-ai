# Moqui MCP — Reusable Code Inventory

## What to Extract (Live Code, Not Dead)

### 1. Security Discovery Queries
**The core access-control pattern** — queries that determine what a user can see/do:

```groovy
// What entities can this user view?
def userGroups = ec.user.getUserGroupIdSet().collect { it }
def aacvList = ec.entity.find("moqui.security.ArtifactAuthzCheckView")
    .condition("userGroupId", userGroups)
    .condition("artifactTypeEnumId", "AT_ENTITY")  // or "AT_XML_SCREEN", "AT_SERVICE"
    .condition("authzActionEnumId", "AUTHZA_VIEW")
    .useCache(true)
    .disableAuthz()   // needed to query the security tables themselves
    .list()
```

Used in `McpServices.xml` lines ~277 and ~2474 to discover:
- **Entities** a user can access (`AT_ENTITY`)
- **Screens** a user can access (`AT_XML_SCREEN`)
- Could also query `AT_SERVICE` for service access

### 2. McpToolAdapter — Clean Tool-to-Service Mapping
**`src/main/groovy/org/moqui/mcp/adapter/McpToolAdapter.groovy`**
- Static `TOOL_SERVICE_MAP` (tool name → Moqui service name)
- `callTool(ec, toolName, args)` — runs through Moqui RBAC (no `disableAuthz`)
- `listTools()` — returns available tool definitions
- Handles `ArtifactAuthorizationException` cleanly
- **This is the tool dispatch pattern to reuse**

### 3. Agent Execution Environment
**`service/AgentServices.xml`** — complete agent loop:
- `process#LLMRequest` — async LLM request via SystemMessage queue
- `run#AgentTaskTurn` — single turn: load config → build messages → call LLM → execute tool calls → recurse or finish
- `call#McpToolWithDelegation` — **impersonation bridge**: agent runs as service user, delegates tool execution as target user via `ec.user.internalLoginUser(runAsUserId, false)`
- `call#OpenAiChatCompletion` — generic OpenAI-compatible REST client
- `poll#AgentQueue` — scheduled queue poller

**`service/Agent.secas.xml`** — SECA trigger:
- On `create#CommunicationEvent` where `toPartyId == 'AGENT_CLAUDE_PARTY'` → creates LLM request

### 4. Entity Model
**`entity/AgentEntities.xml`**:
- `extend-entity SystemMessage` — adds `requestedByPartyId`, `effectiveUserId`, `aiConfigId`, `callbackServiceName`, `llmResponse`
- `ProductStoreAiConfig` — per-store LLM config (endpoint, model, apiKey, temperature)

### 5. Screen Semantic Extraction (Inside McpServices.xml)
The `convertToAriaTree` and `convertToCompactFormat` closures (~1000 lines inside `execute#ScreenAsMcpTool`) — convert screen render output to structured ARIA accessibility trees. This is valuable but currently embedded inline in the service script. Should be extracted to a class.

## What Is Dead / Should Be Cut

- **MCP Protocol Transport**: `EnhancedMcpServlet`, SSE transport, JSON-RPC dispatch — moqui-pi uses a constrained GroovyShell, not MCP protocol
- **McpSessionAdapter**: In-memory session map (ConcurrentHashMap) — moqui-pi uses entity-backed sessions
- **Resources endpoints** (`mcp#ResourcesList`, `mcp#ResourcesRead`): generic entity browsing, redundant with the shell
- **Prompts endpoints** (`mcp#PromptsList`, `mcp#PromptsGet`): wiki-based prompt templates, can be simplified
- **Batch operations** (`mcp#BatchOperations`): noted as "hidden until fixed" in comments
- **SearchScreens OpenSearch integration**: keyword + OS search over screen index — useful but secondary
- **Debug/status services** (`debug#ComponentStatus`, `mcp#Ping`): development artifacts
- **Multiple render modes**: text, html, mcp modes — only "aria" and "compact" are useful
