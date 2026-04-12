# PLAN.md — Moqui Pi Component Development Strategy

## Goal
Build `moqui-pi`: a Moqui component providing a constrained AI agent execution environment. Extract and reuse proven patterns from `moqui-mcp`, replacing the MCP protocol layer with a constrained GroovyShell that enforces Moqui RBAC on every operation.

---

## Architecture Mapping

| Pi-Mono Concept | Moqui Pi Implementation | Moqui Primitive |
|---|---|---|
| AgentSession | `PiSession` entity + `PiSessionMessage` entity | Entity, SECA |
| Tool (defineTool) | Moqui service definitions registered via `PiTool` entity | Service XML |
| Extension (ExtensionAPI) | SECA rules on pi services; Groovy tool wrappers | SECA, ECA |
| ResourceLoader / Skills | Content/WikiPage entities storing instruction docs | Content entities |
| SessionManager (JSONL tree) | `PiSession` with parentSessionId for branching | Entity relationship |
| Compaction | Service summarizing PiSessionMessage history | Scheduled service |
| Events (tool_call, tool_result) | SECAs on `pi#*` services | SECA |
| Constrained Shell | `PiAgentShell` — GroovyShell with safe tool objects | Groovy Binding |
| System Prompt | Composed from skills + tool descriptions + screen docs | Service-generated string |
| LLM call | Extracted from `AgentServices.call#OpenAiChatCompletion` | RestClient |

---

## What to Extract from moqui-mcp (and What to Cut)

### Extract — Proven, Working Code

| What | Source | Why |
|---|---|---|
| **Security discovery queries** | `McpServices.xml` ~L277, L2474 | `ArtifactAuthzCheckView` query pattern determines what entities/screens/services a user can access — the foundation of RBAC-aware tool discovery |
| **McpToolAdapter** | `src/.../adapter/McpToolAdapter.groovy` | Clean tool→service dispatch, RBAC enforcement, `ArtifactAuthorizationException` handling — becomes the shell's tool object base |
| **Agent execution loop** | `AgentServices.xml` `run#AgentTaskTurn` | Think→Act→Observe state machine, user delegation via `internalLoginUser()`, SystemMessage queue pattern — becomes the pi agent runner |
| **Entity model** | `AgentEntities.xml` | `SystemMessage` extensions, `ProductStoreAiConfig` — proven LLM config and task queue entities |
| **SECA triggers** | `Agent.secas.xml` | CommunicationEvent → agent task pattern — reusable event-driven agent activation |
| **Screen semantic extraction** | `McpServices.xml` `convertToAriaTree`, `convertToCompactFormat` | Screen→structured state for LLM consumption — extract from inline closures to a class |

### Cut — Dead or Replaced by Pi Architecture

| What | Why |
|---|---|
| MCP protocol transport (EnhancedMcpServlet, SSE) | Replaced by constrained GroovyShell |
| McpSessionAdapter (in-memory ConcurrentHashMap) | Replaced by entity-backed sessions |
| Resources endpoints (entity browsing) | Shell provides direct entity access |
| Prompts endpoints | Simplified skill/content model |
| Batch operations | Never worked ("hidden until fixed") |
| Multiple render modes (text, html, mcp) | Keep only aria + compact |
| Debug/status services | Development artifacts |
| OpenSearch screen indexing | Secondary, add later if needed |

---

## Phased Development

### Phase 1: Constrained Shell + Security Foundation
**Milestone**: Agent logs in, gets a shell with tool objects, calls are filtered by RBAC.

1. **Component skeleton**: `moqui-pi/component.xml`, entities, build.gradle
2. **Extract `ArtifactAuthzCheckView` queries into a reusable service**:
   - `pi#GetAccessibleEntities(userGroupIdSet)` → entity list
   - `pi#GetAccessibleScreens(userGroupIdSet)` → screen list
   - `pi#GetAccessibleServices(userGroupIdSet)` → service list
3. **PiAgentShell**: Extend GroovyShell pattern from `GroovyShellEndpoint`
   - Binding contains: `services`, `entities`, `screens` tool objects
   - Each tool object wraps Moqui API calls through `ArtifactAuthzCheckView` — only exposes what user can access
   - **Never** `disableAuthz()` for user-facing operations
   - Session-scoped `ExecutionContext` bound to logged-in user
4. **WebSocket endpoint**: Adapt `GroovyShellEndpoint` lifecycle (open/message/close, ECI binding)
5. **Basic RBAC test**: user with no entity-create permission → blocked through shell

### Phase 2: Tool Registry + Agent Loop
**Milestone**: Tools are discoverable entities; agent runs a Think→Act→Observe loop.

1. **PiTool entity**: name, description, parameter schema (from service definition), service mapping
2. **Extract and adapt `McpToolAdapter`** as the shell's tool dispatch layer
3. **Extract and adapt `AgentServices.run#AgentTaskTurn`**: the agent state machine
4. **Extract `ProductStoreAiConfig`** and `call#OpenAiChatCompletion`: LLM integration
5. **Tool call entity**: `PiToolCall` for audit trail
6. **Extract screen semantic extraction** (`convertToAriaTree`) into `PiScreenTool.groovy`
7. **Agent loop test**: prompt → LLM call → tool call → observation → continue

### Phase 3: Session Management + Skills
**Milestone**: Multi-turn sessions with context management and skill injection.

1. **PiSession / PiSessionMessage entities**: session lifecycle, message log, branching
2. **System prompt composition**: assemble from skills (WikiPage), tool descriptions, screen docs
3. **Skill/WikiPage integration**: skills loaded from WikiSpace pages
4. **Message compaction**: summarize old messages at context window threshold
5. **Session services**: create, resume, fork, compact, destroy

### Phase 4: Extension Points + Production
**Milestone**: Pluggable extensions via SECA/ECA; production-ready.

1. **SECA extension patterns**: document how to add permission gates, audit logging, custom tools
2. **ECA reactions**: Content entity changes → skill reload, session notifications
3. **Prompt-as-service-engine**: new service type where actions contain natural language
4. **Admin screens**: session management, tool registry, audit log viewer
5. **Vector search** (optional): OpenSearch for semantic search over tools/skills/history

---

## Key Technical Decisions

1. **Constrained Shell, not unconstrained GroovyShell.** The existing `GroovyShellEndpoint` runs with `disableAuthz()`. Moqui Pi binds only safe tool objects that query `ArtifactAuthzCheckView` to determine what's available, and enforce RBAC on every call. No `disableAuthz()` for user operations.

2. **Extract from moqui-mcp, don't rebuild.** The agent loop, tool adapter, LLM client, entity model, screen extraction, and security queries are proven code. Extract, adapt, cut the MCP protocol layer.

3. **Screens as the primary interaction surface.** Moqui screens provide the most complete RBAC. The `screens` tool object renders screens programmatically via `ScreenRender` API and returns structured state.

4. **SECA/ECA for extensions, not new infrastructure.** Pi-mono uses TypeScript extensions. Moqui Pi uses SECAs — a pattern Moqui developers already know. SECAs on `pi#CallTool` for permission gates and audit.

5. **Entity-backed sessions.** Pi-mono uses JSONL files. Moqui Pi uses database entities for persistence, querying, and clustering.

---

## Dependencies & Integrations

| Dependency | Purpose | Status |
|---|---|---|
| moqui-framework | Core: entities, services, screens, security | Submodule |
| mantle-udm | Universal data model | Runtime |
| mantle-usl | Universal service library | Runtime |
| OpenSearch | Vector search (Phase 4) | Optional |
| LLM API (OpenAI-compatible) | Model inference | External |

---

## Component Structure (Target)

```
moqui-pi/
├── component.xml
├── build.gradle
├── entity/
│   └── PiEntities.xml            # PiSession, PiSessionMessage, PiTool, PiToolCall, PiSkill
├── service/
│   ├── PiServices.xml            # Session lifecycle, tool dispatch, LLM call
│   ├── PiSecurityServices.xml    # ArtifactAuthzCheckView queries (extracted)
│   ├── PiAgentServices.xml       # Agent loop (extracted from AgentServices)
│   └── Pi.secas.xml              # Permission gates, audit, triggers
├── screen/
│   └── PiAdminScreens.xml        # Admin UI
├── data/
│   └── PiSeedData.xml            # Permissions, artifact groups
├── src/main/groovy/org/moqui/pi/
│   ├── PiAgentShell.groovy       # Constrained GroovyShell
│   ├── PiAgentEndpoint.groovy    # WebSocket endpoint
│   ├── PiToolDispatch.groovy     # Extracted from McpToolAdapter
│   ├── PiScreenTool.groovy       # Extracted from convertToAriaTree
│   └── PiLlmClient.groovy        # Extracted from OpenAiChatCompletion
└── test/
    └── PiShellTests.groovy       # RBAC, tool dispatch, session tests
```

---

## Success Criteria

1. **Security**: Every tool call passes through Moqui artifact authorization. User with no entity-create permission cannot create entities through the agent. `disableAuthz()` never called for user operations.
2. **Tool Coverage**: Agent can call Moqui services, query entities, and render screens — all through tool objects filtered by user permissions.
3. **Session Persistence**: Multi-turn sessions survive server restart. Branching and compaction work.
4. **Screen Interaction**: Agent can browse screens, read structured state, execute transitions.
5. **Extensibility**: New tools added by registering Moqui services + SECAs. No code changes for permission gates or audit.
6. **Prompt-as-Service**: Natural language in a Moqui service action is processed by the LLM agent and produces service results.
