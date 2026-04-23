# PLAN: Extract LLM Runtime from moqui-mcp into moqui-ai

**Goal**: Extract the LLM prompt processing code from `moqui-mcp` into a clean, generic component in `moqui-ai`. Initial tools: entity find and service invocation. `moqui-mcp` refactored to just an MCP tool provider.

---

## Core Architecture Mapping

| Concern | Current (moqui-mcp) | Target (moqui-ai) | Stays in moqui-mcp |
|---------|---------------------|--------------------|--------------------|
| AI Config Entity | `moqui.mcp.agent.ProductStoreAiConfig` | `moqui.ai.ProductStoreAiConfig` ✅ done | — |
| SystemMessage Extensions | `AgentEntities.xml` extend-entity | `AiEntities.xml` (needs move) | — |
| LLM HTTP Client | `AgentServices.call#OpenAiChatCompletion` | `AiServices.call#LlmChatCompletion` ✅ done | — |
| Async Task Submission | `AgentServices.process#LLMRequest` | `AiServices.submit#LlmTask` | — |
| Agent Turn Loop | `AgentServices.run#AgentTaskTurn` (static maps) | `AiServices.process#AgentTurn` (entity-driven) | — |
| Tool Dispatch | `AgentServices.call#McpToolWithDelegation` → `McpToolAdapter.TOOL_SERVICE_MAP` | Generic: query `AiTool` → `ec.service.sync().name(tool.serviceName)` | — |
| Queue Poller | `AgentServices.poll#AgentQueue` | `AiServices.poll#TaskQueue` | — |
| Callback Handler | `AgentServices.callback#CommunicationEvent` | `AiServices.callback#CommunicationEvent` | — |
| SECA Rules | `Agent.secas.xml` | `Ai.secas.xml` | — |
| Tool Registry | Hardcoded `McpToolAdapter.TOOL_SERVICE_MAP` + `TOOL_DESCRIPTIONS` | `AiTool` entity + seed data | — |
| MCP Protocol (JSON-RPC/SSE) | `EnhancedMcpServlet`, `SseTransport`, `McpSessionAdapter` | — | ✅ stays |
| MCP Tool Services | `McpServices.xml` (BrowseScreens, etc.) | — | ✅ stays, registered via `AiTool` seed data |
| Screen Rendering | `CustomScreenTestImpl`, `WebFacadeStub`, `UiNarrativeBuilder` | — | ✅ stays |
| MCP-Specific Data | Security, prompts, screen docs | — | ✅ stays |

---

## Phased Development

### Phase 1: Entity Layer & Tool Registry
**Deliverable**: `AiTool` entity, seed data for entity/service tools, enum data.

| Task | File | Status |
|------|------|--------|
| Create `AiTool` entity (toolName, toolProviderEnumId, serviceName, description, inputSchema, enabled) | `moqui-ai/entity/AiEntities.xml` | 🔲 |
| Add `extend-entity SystemMessage` with LLM fields (move from moqui-mcp) | `moqui-ai/entity/AiEntities.xml` | 🔲 |
| Create `AiToolProvider` EnumerationType + provider enums | `moqui-ai/data/AiEnumData.xml` | 🔲 (update) |
| Create seed tool registrations for entity find & service invocation | `moqui-ai/data/AiToolData.xml` | 🔲 |
| Create agent party/user, queue poller ServiceJob, SystemMessageTypes | `moqui-ai/data/AiConfigData.xml` | 🔲 (update) |
| Create agent user group + artifact authz | `moqui-ai/data/AiSecurityData.xml` | 🔲 |
| Update `component.xml` to load all data files | `moqui-ai/component.xml` | 🔲 |

### Phase 2: Service Layer Extraction
**Deliverable**: All AI services running from moqui-ai with entity-driven tool dispatch.

| Task | File | Status |
|------|------|--------|
| Move `call#OpenAiChatCompletion` → `call#LlmChatCompletion` (already done, verify completeness) | `moqui-ai/service/AiServices.xml` | ✅ partial |
| Create `submit#LlmTask` (extract from `process#LLMRequest`, use new SystemMessage extensions) | `moqui-ai/service/AiServices.xml` | 🔲 |
| Create `process#AgentTurn` with entity-driven tool dispatch (query `AiTool`, impersonate, call service) | `moqui-ai/service/AiServices.xml` | 🔲 |
| Create `poll#TaskQueue` (extract from `poll#AgentQueue`) | `moqui-ai/service/AiServices.xml` | 🔲 |
| Create `callback#CommunicationEvent` (extract from moqui-mcp) | `moqui-ai/service/AiServices.xml` | 🔲 |
| Create `find#Entity` tool service | `moqui-ai/service/AiToolServices.xml` | 🔲 |
| Create `invoke#Service` tool service | `moqui-ai/service/AiToolServices.xml` | 🔲 |
| Create SECA rules (CommEvent → agent task trigger) | `moqui-ai/service/Ai.secas.xml` | 🔲 |

### Phase 3: Refactor moqui-mcp
**Deliverable**: moqui-mcp depends on moqui-ai, no agent code remains.

| Task | File | Status |
|------|------|--------|
| Add `<depends-on name="moqui-ai" />` to moqui-mcp `component.xml` | `moqui-mcp/component.xml` | 🔲 |
| Remove `AgentEntities.xml` (moved to moqui-ai) | `moqui-mcp/entity/` | 🔲 |
| Remove `AgentServices.xml` (moved to moqui-ai) | `moqui-mcp/service/` | 🔲 |
| Remove `Agent.secas.xml` (moved to moqui-ai) | `moqui-mcp/service/` | 🔲 |
| Remove agent data files (`AgentData.xml`, `AgentEnumData.xml`) | `moqui-mcp/data/` | 🔲 |
| Create `data/AiToolData.xml` with MCP screen tool registrations | `moqui-mcp/data/` | 🔲 |
| Slim down `McpToolAdapter`: remove `TOOL_SERVICE_MAP`, `TOOL_DESCRIPTIONS`, `listTools()`, `callTool()` | `moqui-mcp/src/.../McpToolAdapter.groovy` | 🔲 |
| Update `McpServices.xml` to use `AiTool` entity query instead of `McpToolAdapter` static maps | `moqui-mcp/service/McpServices.xml` | 🔲 |
| Update `UpdateAgentConfig.xml` references | `moqui-mcp/service/` | 🔲 |
| Remove `data/McpSecuritySeedData.xml` agent-specific parts (keep MCP_USER) | `moqui-mcp/data/` | 🔲 |

### Phase 4: Testing & Verification
**Deliverable**: Working end-to-end with both MCP client path and direct API path.

| Task | Status |
|------|--------|
| Verify entity find tool works through agent turn loop | 🔲 |
| Verify service invocation tool works through agent turn loop | 🔲 |
| Verify MCP screen tools still work via MCP protocol | 🔲 |
| Verify async queue poller processes tasks | 🔲 |
| Verify CommEvent callback produces correct responses | 🔲 |
| Verify agent authorization (user impersonation + service authz) | 🔲 |

---

## Key Technical Decisions

1. **`AiExposedService` entity as tool registry** — not `ArtifactGroup`, `ServiceJob`, or `Enumeration` (see [wiki/moqui-framework-reference.md](wiki/moqui-framework-reference.md) for full evaluation). Gap is specifically LLM tool metadata (description, inputSchema).

2. **Every tool IS a Moqui service** — agent turn loop queries `AiExposedService`, sends definitions to LLM, dispatches via `ec.service.sync().name(tool.serviceName).parameters(toolArgs).call()`. No special tool-level authz needed.

3. **Seed data registration** — components register tools via `data/AiToolData.xml` (containing `AiExposedService` records) in their own directories. MCP "adds itself in" by including seed data.

4. **Authorization via standard Moqui security** — `ArtifactGroup`/`ArtifactAuthz` for policy, `ec.user.internalLoginUser()` for identity switching. Orthogonal to tool registry.

5. **SystemMessage as async backbone** — `SystemMessageType.consumeServiceName` routes `SmtyLlmRequest` and `SmtyAgentTask` messages to the agent turn service. Status flow: `SmsgReceived` → `SmsgConsumed` / `SmsgConfirmed` / `SmsgError`.

6. **No new Java/Groovy classes for tools** — tool registry is entity-driven, not classpath-scanned. Simpler, matches Moqui patterns.

---

## Dependencies & Integrations

```
moqui-framework (not modified)
    ↑
moqui-ai (new component)
  - entities: AiTool, ProductStoreAiConfig, extend-entity SystemMessage
  - services: LLM client, agent turn, queue poller, callbacks, tool services
  - depends on: moqui-framework only
    ↑
moqui-mcp (refactored)
  - MCP protocol: JSON-RPC, SSE, session management
  - MCP tool services: screen browsing, rendering
  - screen macros for MCP render mode
  - depends on: moqui-ai (via <depends-on>), SimpleScreens
```

**Not modified**: `moqui-pi` (empty submodule), `pi-mono` (development harness)

---

## Success Criteria

- [ ] `moqui-ai` builds and loads independently with no errors
- [ ] `AiTool` entity stores tool definitions; entity find and service invocation tools registered as seed data
- [ ] `process#AgentTurn` queries `AiTool` for tools, sends to LLM, dispatches by `serviceName`
- [ ] `moqui-mcp` contains zero agent/LLM code — only MCP protocol + MCP-specific tool services
- [ ] `moqui-mcp` `component.xml` has `<depends-on name="moqui-ai" />`
- [ ] MCP screen tools (browse, search, get details) still work end-to-end via MCP protocol
- [ ] Entity find tool returns data from Moqui entities via agent turn loop
- [ ] Service invocation tool calls Moqui services via agent turn loop
- [ ] Async queue processes tasks: `SmtyLlmRequest` → agent turn → callback
- [ ] Agent executes tools under impersonated user with standard Moqui authz

---

## Research References

| Doc | Location | Purpose |
|-----|----------|---------|
| Subproject Map | [wiki/SUBPROJECTS.md](wiki/SUBPROJECTS.md) | Paths, roles, links |
| moqui-ai Architecture | [wiki/moqui-ai-planning.md](wiki/moqui-ai-planning.md) | Entity-driven tool registry (`AiExposedService`), dispatch model |
| moqui-mcp Architecture | [wiki/moqui-mcp-architecture.md](wiki/moqui-mcp-architecture.md) | What moves, what stays, what gets deleted |
| Framework Reference | [wiki/moqui-framework-reference.md](wiki/moqui-framework-reference.md) | Framework entities evaluated, patterns used |
