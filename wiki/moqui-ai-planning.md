# Subproject: moqui-ai

## Status
Phase 1 scaffolding exists. Component loads, has entity definitions, one working service, and seed data. Still needs SystemMessage extensions, remaining Phase 1 services, and data files.

## Role
Generic AI/LLM integration component for Moqui. Provides the LLM runtime that moqui-mcp and other components depend on.

---

## Architecture

### Entity-Driven Tool Registry

moqui-ai uses a single entity (`AiTool`) as the tool registry. Tools are registered via seed data — no Java/Groovy interfaces, no classpath scanning.

**Why not reuse existing framework entities?** See the evaluation in [moqui-framework-reference.md](moqui-framework-reference.md). Summary:
- `ArtifactGroup`/`ArtifactGroupMember` — for authorization policy, not tool metadata (no description, no inputSchema)
- `ServiceJob` — for scheduling, not tool enumeration
- `SystemMessageType` — for message routing, not tools
- `ServiceRegister` — unused stub, wrong shape
- `Enumeration` — used for *grouping* tool providers, but not for tool metadata

The gap is specifically **LLM tool metadata** (description, input schema). `AiTool` fills that gap.

### Dispatch Model

Every tool IS a Moqui service. The agent turn loop:
1. Queries `AiTool` for all enabled tools
2. Sends tool definitions to LLM as OpenAI function-calling tools
3. When LLM selects a tool, looks up `tool.serviceName` from `AiTool`
4. Impersonates effective user via `internalLoginUser`
5. Calls `ec.service.sync().name(tool.serviceName).parameters(toolArgs).call()`

Standard Moqui service authorization applies. No special tool-level authz.

### Registration Model

Components register tools via seed data in their `data/` directories:

```xml
<moqui.ai.AiTool toolName="moqui_browse_screens" toolProviderEnumId="AitpMcp"
    serviceName="McpServices.mcp#BrowseScreens"
    description="Browse Moqui screen hierarchy"
    inputSchema='{"type":"object","properties":{"path":{"type":"string"}}}'/>
```

MCP support "adds itself in" by including `AiTool` seed data. Future components do the same.

### Authorization Model

Orthogonal to tool registry. Uses existing Moqui security:
- `ArtifactGroup` + `ArtifactGroupMember` + `ArtifactAuthz` for authorization policy
- `ec.user.internalLoginUser()` for identity switching in agent turn loop
- Each tool service enforces its own authz through standard service permissions

---

## Current Contents (What Exists Now)

### Entities (`entity/AiEntities.xml`) ✅
- `ProductStoreAiConfig` — per-store AI service configuration (endpointUrl, apiKey, modelName, temperature, maxTokens)
  - Composite PK: `productStoreId` + `aiConfigId`
  - Package `moqui.ai`, use `configuration`, cache `true`
  - Relationships to ProductStore, Enumeration (AiServiceType), SystemMessage (PromptTemplate)

### Services (`service/AiServices.xml`) ✅ partial
- `call#LlmChatCompletion` ✅ — OpenAI-compatible API client
  - Takes explicit params OR reads from `ProductStoreAiConfig`
  - POST to `<endpointUrl>/v1/chat/completions`
  - Handles Bearer auth, tools, temperature, maxTokens
  - Returns `response`, `responseText`, `httpStatus`, `error`
  - Timeouts: 30s connect, 120s read

### Seed Data ✅ partial
- `data/AiEnumData.xml` — AI service type enums (AistOpenAi, AistVllm, AistLlamaCpp, AistAnthropic, AistOllama)
- `data/AiConfigData.xml` — Default ProductStoreAiConfig (llama.cpp on crunchy)

## Still Needed for Phase 1

### Entity Extensions
- `extend-entity SystemMessage` — LLM fields from moqui-mcp `AgentEntities.xml`:
  - `requestedByPartyId`, `effectiveUserId`, `productStoreId`, `aiConfigId`
  - `rootCommEventId`, `parentSystemMessageId`
  - `callbackServiceName`, `callbackParameters`
  - `sourceTypeEnumId`, `sourceId`, `llmResponse`
  - Relationships: Party (RequestedBy), ProductStore, ProductStoreAiConfig, parent/child SystemMessage

### Services
- `submit#LlmTask` — creates SystemMessage(SmtyLlmRequest, SmsgReceived), returns immediately
- `poll#TaskQueue` — queries pending SystemMessages, calls process#AgentTurn for each
- `callback#CommunicationEvent` — saves LLM response as CommunicationEvent in thread

### Seed Data
- SystemMessageType records: SmtyLlmRequest, SmtyLlmResponse (and SmtyAgentTask for Phase 2)
- Agent party + UserAccount + UserGroup + ArtifactAuthz
- ServiceJob for queue poller

### SECA Rules
- CommunicationEvent → agent task trigger (move from moqui-mcp)

## Phase 2+ (Planned, Not Started)

### Tool Registry
- `AiExposedService` entity (toolName, serviceName, description, enabled)
- JSON Schema auto-derivation from service definitions
- `process#AgentTurn` rewritten for entity-driven tool dispatch

### Tool Services (`service/AiToolServices.xml`)
- `find#Entity` — entity find/query tool
- `invoke#Service` — service invocation tool

### Seed Data
- `data/AiToolData.xml` — entity/service tool registrations

---

## Dependencies
- **moqui-framework** (entities, services, execution context, SystemMessage, Enumeration)
- Does NOT depend on moqui-mcp (moqui-mcp will depend on moqui-ai in Phase 4)

## Source Reference: moqui-mcp Agent Code

The code to extract lives in these moqui-mcp files:
- `service/AgentServices.xml` — all agent services (LLM client, queue poller, turn loop, callback, tool bridge)
- `entity/AgentEntities.xml` — ProductStoreAiConfig entity + SystemMessage extend-entity
- `data/AgentData.xml` — agent party/user, queue poller job, SystemMessageType records
- `data/AgentEnumData.xml` — AI service type enums
- `service/Agent.secas.xml` — SECA: CommEvent → agent task trigger

## Not In Scope
- MCP protocol handling (stays in moqui-mcp)
- Screen rendering / MARIA (stays in moqui-mcp)
- Servlet/transport layer (stays in moqui-mcp)

---

## Framework Patterns Used

| Pattern | Entity/Service | Used For |
|---------|---------------|----------|
| Entity + seed data | `AiTool` | Tool registry |
| `EnumerationType` | `AiToolProvider` | Tool provider categorization |
| `extend-entity` | `SystemMessage` | LLM/agent fields |
| `SystemMessageType.consumeServiceName` | `SmtyLlmRequest`, `SmtyAgentTask` | Route messages to agent turn service |
| `ServiceJob` + cron | `AgentQueuePoller` | Queue poller scheduling |
| `ArtifactGroup`/`ArtifactAuthz` | Agent user group → delegation services | Agent authorization |
| SECA rules | `AgentTriggerOnCommunication` | CommEvent → agent task trigger |
