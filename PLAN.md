# PLAN.md — moqui-ai Extraction & moqui-mcp Refactoring

## Goal

Extract the LLM prompt processing code from **moqui-mcp** into a clean, generic **moqui-ai** component. Refactor moqui-mcp to be purely an MCP tool provider that depends on moqui-ai for AI capabilities.

---

## Core Architecture Mapping

| Concern | Current Location (moqui-mcp) | Target Location | Rationale |
|---------|------------------------------|-----------------|-----------|
| OpenAI-compatible LLM client | `AgentServices.call#OpenAiChatCompletion` | **moqui-ai** `AiServices.xml` | Generic — no MCP dependency |
| LLM request lifecycle | `AgentServices.process#LLMRequest` | **moqui-ai** `AiServices.xml` | Generic async pattern via SystemMessage |
| Agent task turn loop | `AgentServices.run#AgentTaskTurn` | **moqui-ai** `AiServices.xml` | Think→Act→Observe, tool-agnostic |
| Queue poller job | `AgentServices.poll#AgentQueue` | **moqui-ai** `AiServices.xml` | Generic scheduler |
| Callback framework | `AgentServices.callback#CommunicationEvent` | **moqui-ai** `AiServices.xml` | Pluggable response handlers |
| Tool registry | Hard-coded in `McpToolAdapter` static maps | **moqui-ai** — derived from service definitions at runtime | Services already have typed params + descriptions |
| AI config entity | `entity/AgentEntities.xml` → `ProductStoreAiConfig` | **moqui-ai** `entity/AiEntities.xml` | Generic per-store AI config |
| SystemMessage extensions | `entity/AgentEntities.xml` → extend `SystemMessage` | **moqui-ai** `entity/AiEntities.xml` | LLM fields belong with AI layer |
| Agent seed data | `data/AgentData.xml`, `AgentEnumData.xml` | **moqui-ai** `data/` | Enum types, message types, poller job |
| Prompt service engine | (does not exist) | **moqui-ai** `src/` | New `type="prompt"` service engine |
| MCP servlet + transport | `EnhancedMcpServlet`, SSE adapters | **moqui-mcp** (unchanged) | Protocol-specific |
| MCP tool dispatch | `McpToolAdapter`, `McpServices.xml` | **moqui-mcp** (unchanged) | MCP protocol tools |
| Screen rendering / MARIA | `CustomScreenTestImpl`, FTL macros | **moqui-mcp** (unchanged) | Screen-specific |
| Wiki prompts/docs | `data/McpPromptsData.xml`, `McpScreenDocsData.xml` | **moqui-mcp** (unchanged) | MCP-contextual |
| MCP security | `data/McpSecuritySeedData.xml` | **moqui-mcp** (unchanged) | MCP user/authz |

## Post-Extraction Dependency Graph

```
moqui-framework
    ↑          ↑
    |          |
moqui-ai    (other components)
    ↑
    |
moqui-mcp  ← depends on moqui-ai for LLM runtime
```

---

## Layered Architecture

The design builds in three dependency layers, each usable on its own:

### Layer 1: LLM Plumbing (Remote System Message)

The most fundamental capability: **send text to an LLM and get a response back**, using Moqui's existing SystemMessage infrastructure as the async backbone.

```
Client → SystemMessage (queue)
              ↓
         poll#TaskQueue picks it up
              ↓
         call#LlmChatCompletion sends to OpenAI-compatible API
              ↓
         Response written back to SystemMessage
              ↓
         Callback notification
```

This is "remote system message" — treat the LLM as an external system that Moqui communicates with via the same SystemMessage pattern used for email, SMS, etc.

**Entities:** `ProductStoreAiConfig`, SystemMessage extensions (LLM fields)
**Services:** `call#LlmChatCompletion`, `submit#LlmTask`, `poll#TaskQueue`, `callback#CommunicationEvent`

At the end of this layer, you can submit a prompt and get an LLM response asynchronously through Moqui's standard message infrastructure. No tools, no agent loop — just prompt in, response out.

### Layer 2: Tool Processing

Builds on Layer 1 to add agentic tool use: the Think→Act→Observe loop where the LLM can call Moqui services as tools.

**Key insight:** Moqui services already have everything an LLM needs to know — typed parameters, descriptions, required/optional markers. There is no need for a separate tool registry entity that duplicates this metadata.

**How tools are discovered:**

```groovy
// Query exposed services — the allowlist
def exposedList = ec.entity.find("moqui.ai.AiExposedService")
    .condition("enabled", "Y").list()

// Derive tool definitions from service definitions at runtime
def openAiTools = exposedList.collect { exposed ->
    def svcDef = ec.service.getDefinition(exposed.serviceName)
    [
        type: "function",
        function: [
            name: exposed.toolName ?: svcDef.serviceName,
            description: exposed.description ?: svcDef.description,
            parameters: buildJsonSchemaFromServiceParams(svcDef)
        ]
    ]
}
```

**How tools are dispatched:**

```groovy
def tool = ec.entity.find("moqui.ai.AiExposedService")
    .condition("toolName", toolCall.function.name).one()
def toolArgs = new JsonSlurper().parseText(toolCall.function.arguments)

// Standard Moqui service call — authz applies normally
ec.user.internalLoginUser(taskMsg.effectiveUserId, false)
def result = ec.service.sync().name(tool.serviceName).parameters(toolArgs).call()
```

**The AiExposedService entity** is a lightweight allowlist, not a metadata registry:

```xml
<entity entity-name="AiExposedService" package="moqui.ai" use="configuration" cache="true">
    <field name="toolName" type="text-short" is-pk="true"/>
    <field name="serviceName" type="text-medium" required="true"/>
    <field name="description" type="text-medium"/>          <!-- optional override -->
    <field name="enabled" type="text-indicator" default="Y"/>
</entity>
```

- `toolName` — the name the LLM sees (defaults to serviceName if not set separately)
- `serviceName` — the Moqui service to dispatch to
- `description` — optional override if the service's own description isn't LLM-friendly enough
- `enabled` — toggle exposure without touching the service

**Why this instead of AiTool with inputSchema:** Services already define their parameters with types, descriptions, and required flags. Auto-deriving the JSON Schema at runtime means the tool definition is always in sync with the service definition — no duplication, no drift.

**Entity:** `AiExposedService`
**Services:** `process#AgentTurn` (the Think→Act→Observe loop)

### Layer 3: Prompt Service Engine

Presents the LLM infrastructure as a native Moqui service engine. A `type="prompt"` service has its body treated as a text template that gets rendered and sent to the LLM.

```xml
<service name="generate#ProductDescription" type="prompt">
    <description>Generate a product description from key attributes</description>
    <in-param name="productName" type="text-medium" required="true"/>
    <in-param name="category" type="text-short"/>
    <in-param name="keyFeatures" type="text-long"/>
    <out-param name="responseText" type="text-long"/>

    Write a compelling product description for ${productName}
    in the ${category} category. Highlight these features: ${keyFeatures}.
    Keep it under 200 words. Use a professional but engaging tone.
</service>
```

The prompt service engine:
1. Resolves `${}` placeholders from input parameters (standard GStringTemplateEngine)
2. Looks up LLM config from `ProductStoreAiConfig`
3. Calls `call#LlmChatCompletion` with the rendered prompt
4. Returns the LLM response as `responseText`

**Why this is the right abstraction:**
- Prompt text lives alongside its typed parameters — no orphaned templates
- Callable like any other Moqui service (sync, async, from SECA rules, from tools)
- Testable directly via ServiceFacade with known inputs
- Shippable as seed data XML
- No new abstraction — the service definition IS the prompt definition

**LLM config resolution:** The service can optionally specify defaults (model, temperature, max tokens) as attributes. At runtime, `ProductStoreAiConfig` values win. This keeps prompts portable across instances with different LLM providers.

**Implementation:** A Java/Groovy class in `src/` that implements Moqui's service engine interface (extends `ServiceEngine` / implements service runner). This is the one piece that requires compiled code rather than inline Groovy.

---

## What Gets Deleted from moqui-mcp

- `McpToolAdapter.TOOL_SERVICE_MAP` / `TOOL_DESCRIPTIONS` static maps — replaced by `AiExposedService` seed data
- `McpToolAdapter.listTools()` / `callTool()` — replaced by entity query + service dispatch
- `AgentServices.call#McpToolWithDelegation` — replaced by generic impersonation + `tool.serviceName` dispatch
- `entity/AgentEntities.xml` — entities moved to moqui-ai
- `data/AgentData.xml`, `data/AgentEnumData.xml` — data moved to moqui-ai

`McpToolAdapter` retains only JSON-RPC protocol method mapping (`METHOD_SERVICE_MAP`) for inbound MCP clients.

---

## Phased Development Approach

### Phase 1: LLM Plumbing — Scaffold + Core Services

Establish moqui-ai as a valid component with the fundamental LLM communication layer.

- Create `component.xml`, `build.gradle`, directory structure
- Define `ProductStoreAiConfig` entity in `entity/AiEntities.xml`
- Define SystemMessage extensions (LLM fields) in `entity/AiEntities.xml`
- Port seed data: AI service type enums, SystemMessageTypes, queue poller job
- Extract `call#LlmChatCompletion` from moqui-mcp
- Extract `submit#LlmTask` (async via SystemMessage)
- Extract `poll#TaskQueue` (queue poller)
- Extract `callback#CommunicationEvent` (response handler)
- Verify: submit a prompt, get an LLM response back through SystemMessage

**Milestone:** moqui-ai can send a prompt to an LLM and return the response via SystemMessage.

### Phase 2: Tool Processing — Agent Turn Loop + Service-Derived Tools

Add agentic tool use on top of the LLM plumbing.

- Define `AiExposedService` entity (lightweight allowlist)
- Extract `process#AgentTurn` from moqui-mcp
  - Rewrite tool assembly: query `AiExposedService`, derive schemas from service definitions
  - Rewrite tool dispatch: call `tool.serviceName` with impersonation
- Implement `buildJsonSchemaFromServiceParams()` utility
- Seed `AiExposedService` data for entity and service tools
- Create `AiToolServices.find#Entity` and `AiToolServices.invoke#Service`
- Verify: agent can use tools in Think→Act→Observe loop

**Milestone:** Agents can call Moqui services as tools, with schemas auto-derived from service definitions.

### Phase 3: Prompt Service Engine

Present the AI infrastructure as a native Moqui service type.

- Implement `PromptServiceEngine` class in `src/`
  - Template rendering from service body text via GStringTemplateEngine
  - LLM config lookup from `ProductStoreAiConfig`
  - Call through `call#LlmChatCompletion`
  - Return response as `responseText` out-param
- Register engine in Moqui's service framework
- Create example prompt services as seed data
- Verify: call a `type="prompt"` service like any other Moqui service

**Milestone:** `type="prompt"` services work — call a service, get an LLM-generated response.

### Phase 4: Refactor moqui-mcp to Depend on moqui-ai

Wire moqui-mcp to moqui-ai and remove duplicated code.

- Add `<depends-on name="moqui-ai"/>` to moqui-mcp's `component.xml`
- Add `AiExposedService` seed data for MCP screen tools
- Remove agent entities/services/data from moqui-mcp
- Clean up `McpToolAdapter` (remove static maps, listTools, callTool)
- Update SECA rules to call moqui-ai services
- Full integration test: MCP client → moqui-mcp → moqui-ai → LLM → tool dispatch

**Milestone:** End-to-end agent flow works with clean two-component architecture.

### Phase 5: Cleanup & Hardening

Finalize with documentation, tests, and dead code removal.

- Remove dead code from moqui-mcp
- Verify all agent demo data works
- Update README.md for both components
- Update AGENTS.md to reflect new boundaries
- Add test coverage for moqui-ai services

**Milestone:** Clean, documented, testable two-component architecture.

---

## Key Technical Decisions

1. **Tools are services — metadata comes from service definitions**
   - `AiExposedService` is an allowlist, not a metadata registry
   - JSON Schema is derived at runtime from service parameter definitions
   - No duplicated `inputSchema` — the service definition is the source of truth
   - Optional description override for when the service description isn't LLM-friendly

2. **LLM plumbing is a remote system message**
   - The LLM is treated as an external system, like email or SMS
   - Moqui's built-in SystemMessage/consume-service pattern is the async mechanism
   - No new queuing infrastructure needed

3. **Prompt service engine makes AI a native Moqui capability**
   - `type="prompt"` services have text bodies that are templates
   - Callable like any other service — no special API
   - Composable: prompt services can call other services, be called by tools, be triggered by SECA

4. **Authorization is orthogonal**
   - Agent turn loop impersonates effective user via `internalLoginUser`
   - Each tool service enforces its own authz through standard Moqui service permissions
   - No special tool-level authz needed

5. **No framework changes**
   - moqui-framework source is untouched
   - Everything is implemented as a standard Moqui component
   - The prompt service engine uses Moqui's existing service engine extension point

6. **Entity ownership: moqui-ai owns AI entity definitions**
   - `ProductStoreAiConfig`, `AiExposedService`, SystemMessage extensions all in moqui-ai
   - moqui-mcp's `entity/AgentEntities.xml` is deleted; `entity/McpCoreEntities.xml` stays

---

## Dependencies & Integrations

| Component | Depends On | Provides To |
|-----------|------------|-------------|
| **moqui-ai** | moqui-framework | LLM services, AI config, tool allowlist, prompt service engine |
| **moqui-mcp** | moqui-framework, moqui-ai, SimpleScreens | MCP protocol, screen tools, MARIA rendering |
| **moqui-framework** | — | Entity/Service/Screen facades, security, SystemMessage |

### External Integrations (unchanged)
- OpenAI-compatible APIs (VLLM, Ollama, OpenAI, Anthropic) via `call#LlmChatCompletion`
- MCP clients (Claude Desktop, IDEs) via `EnhancedMcpServlet`

---

## Success Criteria

1. **Clean separation**: moqui-ai has zero MCP-specific code; moqui-mcp has zero LLM client code
2. **Functional parity**: All existing agent behaviors work identically after extraction
3. **New capabilities**: Entity query and service invocation tools work via agent
4. **Prompt services**: `type="prompt"` services can be defined and called like any other service
5. **Component loads**: Both components load without errors in Moqui runtime
6. **No framework changes**: moqui-framework source is untouched
7. **Dependency direction is correct**: moqui-ai → framework only; moqui-mcp → moqui-ai + framework
8. **Tool extensibility**: New components expose tools by adding `AiExposedService` seed data — no moqui-ai code changes, no duplicated metadata
