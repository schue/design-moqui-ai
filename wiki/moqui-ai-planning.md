# Subproject: moqui-ai

## Status
Empty repository (initialized git, no files yet). Planned as the target for extraction from moqui-mcp.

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

## Will Contain

### Entities (`entity/AiEntities.xml`)
- `ProductStoreAiConfig` — per-store AI service configuration (endpoint, model, apiKey, temperature)
- `AiTool` — tool registry (toolName, toolProviderEnumId, serviceName, description, inputSchema, enabled)
- `extend-entity SystemMessage` — LLM fields (requestedByPartyId, effectiveUserId, callbackServiceName, etc.)

### Services (`service/AiServices.xml`)
- `call#LlmChatCompletion` — OpenAI-compatible API client
- `submit#LlmTask` — async LLM request creation via SystemMessage
- `process#AgentTurn` — agent loop: build messages, call LLM, dispatch tools, handle response
- `poll#TaskQueue` — scheduled queue poller
- `callback#CommunicationEvent` — response callback handler

### Tool Services (`service/AiToolServices.xml`)
- `find#Entity` — entity find/query tool
- `invoke#Service` — service invocation tool

### Seed Data
- `data/AiEnumData.xml` — AI service type enums, `AiToolProvider` enumeration type, tool provider enums
- `data/AiData.xml` — agent party/user, queue poller ServiceJob, SystemMessageTypes
- `data/AiSecurityData.xml` — agent user group, artifact authz
- `data/AiToolData.xml` — entity/service tool registrations

### SECA Rules (`service/Ai.secas.xml`)
- CommunicationEvent → agent task trigger

---

## Dependencies
- **moqui-framework** (entities, services, execution context, SystemMessage, Enumeration)
- Does NOT depend on moqui-mcp (moqui-mcp will depend on moqui-ai)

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
