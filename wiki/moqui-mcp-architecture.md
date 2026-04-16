# Moqui MCP Architecture Reference

## Subproject: moqui-mcp
**Path**: `/workspace/moqui-mcp`

---

## Current State (Pre-Refactoring)

### Key Source Files

| File | Purpose |
|------|---------|
| `src/main/groovy/.../EnhancedMcpServlet.groovy` | JSON-RPC 2.0 / SSE servlet, adapter orchestrator |
| `src/main/groovy/.../adapter/McpToolAdapter.groovy` | Tool name → Moqui service dispatch (static maps) |
| `src/main/groovy/.../adapter/McpSessionAdapter.groovy` | In-memory session registry |
| `src/main/groovy/.../transport/SseTransport.groovy` | SSE event delivery |
| `src/main/groovy/.../adapter/MoquiNotificationMcpBridge.groovy` | Moqui notifications → MCP |
| `src/main/groovy/.../CustomScreenTestImpl.groovy` | Off-request screen rendering |
| `src/main/groovy/.../WebFacadeStub.groovy` | Fake web facade for screen rendering |
| `src/main/groovy/.../UiNarrativeBuilder.groovy` | UI narrative text generation |
| `src/main/groovy/.../McpWidgetSystem.groovy` | Widget type constants |

### Service Definitions

| File | Purpose |
|------|---------|
| `service/McpServices.xml` | MCP protocol services (initialize, tools/call, resources, screen rendering) |
| `service/AgentServices.xml` | Agent runtime: LLM client, tool bridge, queue poller, task turns |
| `service/Agent.secas.xml` | SECA: CommunicationEvent → agent task trigger |
| `service/UpdateAgentConfig.xml` | Model name update utility |

### Entity Definitions

| File | Purpose |
|------|---------|
| `entity/AgentEntities.xml` | `ProductStoreAiConfig`, `SystemMessage` extensions |
| `entity/McpCoreEntities.xml` | Empty (uses framework entities) |

### Data Files

| File | Purpose |
|------|---------|
| `data/McpSecuritySeedData.xml` | User groups, artifact authz, MCP_USER account |
| `data/AgentData.xml` | Agent party, queue poller job, message types |
| `data/AgentEnumData.xml` | AI service type enums |
| `data/McpPromptsData.xml` | Wiki-based prompt templates |
| `data/McpScreenDocsData.xml` | Screen documentation wiki pages |

### Screen Macros

- `screen/macro/DefaultScreenMacros.mcp.ftl` — MCP render mode (semantic capture + ARIA tree)
- `screen/macro/DefaultScreenMacros.any.ftl` — Shared macros

---

## What Moves to moqui-ai

### LLM Processing Services (extract → moqui-ai)
- `AgentServices.call#OpenAiChatCompletion` → `AiServices.call#LlmChatCompletion`
- `AgentServices.process#LLMRequest` → `AiServices.submit#LlmTask`
- `AgentServices.run#AgentTaskTurn` → `AiServices.process#AgentTurn` (rewritten for entity-driven tool dispatch)
- `AgentServices.poll#AgentQueue` → `AiServices.poll#TaskQueue`
- `AgentServices.callback#CommunicationEvent` → `AiServices.callback#CommunicationEvent`

### Entities (extract → moqui-ai)
- `entity/AgentEntities.xml` — `ProductStoreAiConfig`, SystemMessage extensions → `entity/AiEntities.xml`

### Data (extract → moqui-ai)
- `data/AgentData.xml` — Agent party, queue poller job, message types
- `data/AgentEnumData.xml` — AI service type enums
- New: `data/AiToolData.xml` — entity/service tool registrations
- New: `data/AiSecurityData.xml` — agent user/authz

### SECA Rules (extract → moqui-ai)
- `service/Agent.secas.xml` → `service/Ai.secas.xml`

---

## What Stays in moqui-mcp

### MCP Protocol Layer
- `EnhancedMcpServlet` — JSON-RPC 2.0 / SSE transport
- `McpSessionAdapter` — in-memory session management
- `SseTransport` — SSE event delivery
- `MoquiNotificationMcpBridge` — Moqui notifications → MCP

### MCP Tool Services
- `McpServices.xml` — all MCP protocol services (initialize, tools/call, resources, etc.)
- These services are registered as `AiTool` records via seed data

### McpToolAdapter (Slimmed Down)
After refactoring, `McpToolAdapter` loses:
- `TOOL_SERVICE_MAP` static map → replaced by `AiTool` entity records
- `TOOL_DESCRIPTIONS` static map → replaced by `AiTool.description`
- `listTools()` method → replaced by entity query
- `callTool()` method → replaced by generic service dispatch

What remains:
- `METHOD_SERVICE_MAP` — JSON-RPC method → service mapping (for inbound MCP protocol clients)
- `callMethod()` — MCP protocol method dispatch
- Protocol utility methods (`isValidMethod`, `getServiceForMethod`)

### Screen Rendering Infrastructure
- `CustomScreenTestImpl` — off-request screen rendering
- `WebFacadeStub` — fake web facade
- `UiNarrativeBuilder` — narrative text generation
- `McpWidgetSystem` — widget type constants
- Screen macros (`DefaultScreenMacros.mcp.ftl`, `DefaultScreenMacros.any.ftl`)

### MCP-Specific Data
- `data/McpSecuritySeedData.xml` — MCP user/authz
- `data/McpPromptsData.xml` — wiki-based prompt templates
- `data/McpScreenDocsData.xml` — screen documentation wiki pages
- New: `data/AiToolData.xml` — MCP screen tool registrations (`moqui_browse_screens`, etc.)

---

## What Gets Deleted

- `AgentServices.call#McpToolWithDelegation` — replaced by generic impersonation + `tool.serviceName` dispatch
- `entity/AgentEntities.xml` — moved to moqui-ai
- `data/AgentData.xml` — moved to moqui-ai
- `data/AgentEnumData.xml` — moved to moqui-ai
- `service/Agent.secas.xml` — moved to moqui-ai
- `McpToolAdapter.TOOL_SERVICE_MAP` / `TOOL_DESCRIPTIONS` / `listTools()` / `callTool()` — replaced by AiTool entity

---

## Post-Refactoring moqui-mcp component.xml

```xml
<component name="moqui-mcp" version="2.0.0">
    <entity-factory load-path="entity/" />
    <service-factory load-path="service/" />
    <screen-factory load-path="screen/" />
    
    <entity-factory load-data="data/McpSecuritySeedData.xml" />
    <entity-factory load-data="data/McpPromptsData.xml" />
    <entity-factory load-data="data/McpScreenDocsData.xml" />
    <entity-factory load-data="data/AiToolData.xml" />

    <!-- Webapp for MCP servlet -->
    <webapp-list>...</webapp-list>

    <depends-on name="moqui-ai" />
    <depends-on name="SimpleScreens" version="2.2.0"/>
</component>
```

---

## Key Reference: Framework Security Entities

Authorization for agent tool execution uses standard Moqui security:

- **`ArtifactGroup`** (`framework/entity/SecurityEntities.xml`): Named group of artifacts
- **`ArtifactGroupMember`**: Links artifacts to groups (`artifactName` = service name, `artifactTypeEnumId` = `AT_SERVICE`)
- **`ArtifactAuthz`**: Grants user groups access to artifact groups (`authzTypeEnumId`, `authzActionEnumId`)
- **`UserGroup`** / **`UserGroupMember`**: Groups of users for authz
- **`UserGroupPermission`**: Direct permissions for user groups

The agent turn loop does `ec.user.internalLoginUser(effectiveUserId)` before calling any tool service. Standard Moqui service authz applies — no special tool-level authorization needed.
