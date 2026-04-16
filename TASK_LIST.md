# TASK_LIST.md — moqui-ai Extraction Implementation

## Overview

This document contains concrete actionable tasks organized by phase to implement the moqui-ai extraction and moqui-mcp refactoring described in PLAN.md.

The work proceeds in three dependency layers, then integration and cleanup:

| Phase | Layer | What It Establishes |
|-------|-------|-------------------|
| **Phase 1** | LLM Plumbing | Send a prompt, get a response — via SystemMessage |
| **Phase 2** | Tool Processing | Agent turn loop with service-derived tools |
| **Phase 3** | Prompt Service Engine | `type="prompt"` — AI as a native Moqui service type |
| **Phase 4** | Refactor moqui-mcp | Wire moqui-mcp to moqui-ai, remove duplication |
| **Phase 5** | Cleanup & Hardening | Docs, tests, dead code removal |

Each phase builds on the previous. Every phase has a milestone checklist — do not proceed until all items pass.

---

## Phase 1: LLM Plumbing — Scaffold + Core Services

**Goal:** moqui-ai can send a prompt to an LLM and return the response via SystemMessage.

### Tasks

#### P1.1 - Create Component Structure
- [ ] Create `moqui-ai/component.xml`
  - Component name `moqui-ai`, version `0.0.1`
  - No component-level dependencies yet (depends on moqui-framework implicitly)
- [ ] Create `moqui-ai/build.gradle`
  - Follow moqui-mcp pattern (Groovy-based Moqui component)
- [ ] Create directory structure:
  ```
  moqui-ai/
    ├── entity/
    ├── service/
    ├── data/
    └── src/
  ```

#### P1.2 - Define Entities (`entity/AiEntities.xml`)
- [ ] Define `ProductStoreAiConfig` entity:
  - Package `moqui.ai`, use `configuration`, cache enabled
  - Fields: `productStoreId` (PK), `aiEnabled`, `llmApiKey`, `llmBaseUrl`, `llmModel`, `llmTemperature`, `llmMaxTokens`, etc.
  - Relationship to `ProductStore`
- [ ] Define SystemMessage extensions:
  - Extend existing `SystemMessage` entity with LLM-specific fields
  - Fields for: `llmModel`, `llmTemperature`, `llmMaxTokens`, `llmResponseText`, `effectiveUserId`

#### P1.3 - Create Seed Data

##### P1.3.1 - Enumerations (`data/AiEnumData.xml`)
- [ ] AI service type enums (moved from moqui-mcp): `LLMChat`, `AgentTask`, etc.
- [ ] SystemMessage type enums for AI workflow

##### P1.3.2 - SystemMessage Types (`data/AiSystemMessageTypeData.xml`)
- [ ] `LlmRequest` type — routes to `AiServices.call#LlmChatCompletion`
- [ ] `AgentTaskTurn` type — routes to `AiServices.process#AgentTurn` (wired in Phase 2)

##### P1.3.3 - Poller Job (`data/AiPollerJobData.xml`)
- [ ] SystemMessage poller job for AI task queue:
  ```xml
  <moqui.service.schedule.SystemMessagePollerJob pollerJobId="AiTaskQueue"
      description="Process AI task messages"
      consumeServiceName="AiServices.call#LlmChatCompletion"/>
  ```

#### P1.4 - Extract LLM Chat Completion Service
- [ ] Create `moqui-ai/service/AiServices.xml`
- [ ] Move `AgentServices.call#OpenAiChatCompletion` → `AiServices.call#LlmChatCompletion`
  - Same input/output parameters
  - Reads LLM config from `ProductStoreAiConfig`
  - Makes HTTP call to OpenAI-compatible API
  - Returns response text and usage metadata

#### P1.5 - Extract LLM Request Submission Service
- [ ] Move `AgentServices.process#LLMRequest` → `AiServices.submit#LlmTask`
  - Creates a SystemMessage with the prompt
  - Sets message type to `LlmRequest`
  - Returns immediately (async)

#### P1.6 - Extract Queue Poller Service
- [ ] Move `AgentServices.poll#AgentQueue` → `AiServices.poll#TaskQueue`
  - Queries pending SystemMessages of AI types
  - Calls `call#LlmChatCompletion` for each
  - Writes response back to SystemMessage

#### P1.7 - Extract Callback Service
- [ ] Move `AgentServices.callback#CommunicationEvent` → `AiServices.callback#CommunicationEvent`
  - Handles response notification after LLM completes
  - Pluggable via SystemMessage consume pattern

#### P1.8 - Verify LLM Plumbing
- [ ] Start Moqui runtime with moqui-ai component
- [ ] Verify component loads, entities accessible, seed data populated
- [ ] Test: call `submit#LlmTask` with a prompt
- [ ] Test: poller picks up message, calls LLM, writes response
- [ ] Test: callback fires on completion

---

### Phase 1 Milestone Checklist ✅

| Item | Verified? |
|------|-----------|
| moqui-ai/component.xml exists and is valid | ☐ |
| moqui-ai/build.gradle compiles without errors | ☐ |
| ProductStoreAiConfig entity loads | ☐ |
| SystemMessage extensions load with LLM fields | ☐ |
| Seed data: AI enums populated | ☐ |
| Seed data: SystemMessage types populated | ☐ |
| Seed data: poller job registered | ☐ |
| `call#LlmChatCompletion` service registered and callable | ☐ |
| `submit#LlmTask` service registered and callable | ☐ |
| `poll#TaskQueue` service registered and callable | ☐ |
| `callback#CommunicationEvent` service registered | ☐ |
| End-to-end: submit prompt → LLM response received via SystemMessage | ☐ |

---

## Phase 2: Tool Processing — Agent Turn Loop + Service-Derived Tools

**Goal:** Agents can call Moqui services as tools, with schemas auto-derived from service definitions.

### Tasks

#### P2.1 - Define AiExposedService Entity
- [ ] Add to `entity/AiEntities.xml`:
  ```xml
  <entity entity-name="AiExposedService" package="moqui.ai"
          use="configuration" cache="true">
      <field name="toolName" type="text-short" is-pk="true"/>
      <field name="serviceName" type="text-medium" required="true"/>
      <field name="description" type="text-medium"/>
      <field name="enabled" type="text-indicator" default="Y"/>
  </entity>
  ```
  - `toolName` — name the LLM sees (can differ from serviceName)
  - `serviceName` — Moqui service to dispatch to
  - `description` — optional override of the service's own description
  - `enabled` — toggle without touching the service

#### P2.2 - Implement JSON Schema Builder Utility
- [ ] Create utility method `buildJsonSchemaFromServiceParams(ServiceDefinition svcDef)`:
  - Iterates over service in-parameters
  - Maps Moqui types to JSON Schema types (`text-short` → `string`, `number-integer` → `integer`, etc.)
  - Includes parameter descriptions from service definition
  - Marks required parameters
  - Returns a Map suitable for serialization to the LLM

#### P2.3 - Extract Agent Turn Loop Service
- [ ] Move `AgentServices.run#AgentTaskTurn` → `AiServices.process#AgentTurn`
- [ ] **Rewrite tool assembly** — replace hardcoded `McpToolAdapter` with:
  ```groovy
  def exposedList = ec.entity.find("moqui.ai.AiExposedService")
      .condition("enabled", "Y").list()
  def openAiTools = exposedList.collect { exposed ->
      def svcDef = ec.service.getDefinition(exposed.serviceName)
      [
          type: "function",
          function: [
              name: exposed.toolName,
              description: exposed.description ?: svcDef.description,
              parameters: buildJsonSchemaFromServiceParams(svcDef)
          ]
      ]
  }
  ```
- [ ] **Rewrite tool dispatch** — replace `McpToolWithDelegation` with:
  ```groovy
  def exposed = ec.entity.find("moqui.ai.AiExposedService")
      .condition("toolName", toolCall.function.name).one()
  def toolArgs = new JsonSlurper().parseText(toolCall.function.arguments)
  ec.user.internalLoginUser(taskMsg.effectiveUserId, false)
  def result = ec.service.sync().name(exposed.serviceName)
      .parameters(toolArgs).call()
  ```

#### P2.4 - Seed Built-in Tool Exposure Data
- [ ] Create `data/AiToolData.xml`:
  ```xml
  <moqui.ai.AiExposedService toolName="moqui_find_entity"
      serviceName="AiToolServices.find#Entity"
      enabled="Y"/>
  <moqui.ai.AiExposedService toolName="moqui_invoke_service"
      serviceName="AiToolServices.invoke#Service"
      enabled="Y"/>
  ```

#### P2.5 - Implement Entity & Service Tool Services
- [ ] Create `moqui-ai/service/AiToolServices.xml`
- [ ] Implement `find#Entity`:
  - In-params: `entityName` (required), `conditions` (JSON), `fieldList`, `orderBy`, `startRow`, `numRows`
  - Uses EntityFacade to query, returns result list
- [ ] Implement `invoke#Service`:
  - In-params: `serviceName` (required), `parameters` (JSON object)
  - Parses parameters, calls `ec.service.sync().name(serviceName).parameters(params).call()`
  - Returns service result

#### P2.6 - Verify Tool Processing
- [ ] Verify `AiExposedService` entity loads
- [ ] Verify built-in tools appear when agent queries enabled services
- [ ] Verify JSON Schema is correctly derived from service definitions
- [ ] Test agent turn loop: LLM picks a tool, provides args, service is dispatched
- [ ] Test entity query through agent
- [ ] Test service invocation through agent

---

### Phase 2 Milestone Checklist ✅

| Item | Verified? |
|------|-----------|
| AiExposedService entity loads with correct fields | ☐ |
| `buildJsonSchemaFromServiceParams()` utility works | ☐ |
| JSON Schema correctly maps Moqui types to JSON Schema types | ☐ |
| `process#AgentTurn` service registered | ☐ |
| Tool assembly queries AiExposedService (not McpToolAdapter) | ☐ |
| Tool dispatch calls `exposed.serviceName` | ☐ |
| `internalLoginUser` called before tool dispatch | ☐ |
| `AiToolServices.find#Entity` registered and callable | ☐ |
| `AiToolServices.invoke#Service` registered and callable | ☐ |
| moqui_find_entity appears in LLM tool list | ☐ |
| moqui_invoke_service appears in LLM tool list | ☐ |
| Agent can query entities via tool | ☐ |
| Agent can invoke services via tool | ☐ |

---

## Phase 3: Prompt Service Engine

**Goal:** `type="prompt"` services work — call a service, get an LLM-generated response.

### Tasks

#### P3.1 - Implement PromptServiceEngine
- [ ] Create `moqui-ai/src/main/groovy/moqui/ai/PromptServiceEngine.groovy`
- [ ] Implement Moqui service engine interface:
  - Extract service body text (the prompt template)
  - Resolve `${}` placeholders from input parameters using GStringTemplateEngine
  - Look up LLM config from `ProductStoreAiConfig` (by productStoreId param or default)
  - Call `AiServices.call#LlmChatCompletion` with rendered prompt + config
  - Set `responseText` out-param from LLM response
  - Support optional service-level config overrides (model, temperature, max tokens)
- [ ] Register engine in Moqui's service framework

#### P3.2 - Create Example Prompt Services
- [ ] Create `moqui-ai/service/AiPromptServices.xml` with example prompt services:
  ```xml
  <service name="generate#SampleGreeting" type="prompt">
      <description>Generate a sample greeting</description>
      <in-param name="recipientName" type="text-short" required="true"/>
      <in-param name="tone" type="text-short"/>
      <out-param name="responseText" type="text-long"/>

      Write a ${tone ?: 'friendly'} greeting for ${recipientName}.
  </service>
  ```

#### P3.3 - Verify Prompt Service Engine
- [ ] Call `generate#SampleGreeting` via ServiceFacade with test inputs
- [ ] Verify prompt template is rendered correctly (placeholders replaced)
- [ ] Verify LLM receives the rendered text
- [ ] Verify `responseText` out-param contains the LLM response
- [ ] Verify prompt service works in both sync and async modes

#### P3.4 - Test Composability
- [ ] Call a prompt service from within another service (nesting)
- [ ] Call a prompt service from a SECA rule
- [ ] Verify prompt service can be listed as an exposed tool for agent use

---

### Phase 3 Milestone Checklist ✅

| Item | Verified? |
|------|-----------|
| PromptServiceEngine.groovy compiles and registers | ☐ |
| Service body text extracted as prompt template | ☐ |
| `${}` placeholders resolved from in-params | ☐ |
| LLM config looked up from ProductStoreAiConfig | ☐ |
| call#LlmChatCompletion called with rendered prompt | ☐ |
| responseText out-param populated from LLM response | ☐ |
| Example prompt service callable via ServiceFacade | ☐ |
| Prompt service works in sync mode | ☐ |
| Prompt service works in async mode | ☐ |
| Prompt service callable from other services | ☐ |

---

## Phase 4: Refactor moqui-mcp to Depend on moqui-ai

**Goal:** End-to-end agent flow works with clean two-component architecture.

### Tasks

#### P4.1 - Add Dependency
- [ ] Edit `moqui-mcp/component.xml`:
  ```xml
  <depends-on name="moqui-ai"/>
  ```

#### P4.2 - Register MCP Tools as Exposed Services
- [ ] Create `moqui-mcp/data/AiExposedServiceData.xml`:
  ```xml
  <moqui.ai.AiExposedService toolName="moqui_browse_screens"
      serviceName="McpServices.mcp#BrowseScreens"
      enabled="Y"/>
  <moqui.ai.AiExposedService toolName="moqui_render_screen"
      serviceName="McpServices.mcp#RenderScreen"
      enabled="Y"/>
  ```
  - Add all MCP screen/rendering tools currently in `McpToolAdapter`
  - Schema comes from the service definitions — no duplication

#### P4.3 - Remove Agent Entities from moqui-mcp
- [ ] Delete `entity/AgentEntities.xml` (entities now in moqui-ai)
- [ ] Verify `entity/McpCoreEntities.xml` remains unchanged

#### P4.4 - Clean Up McpToolAdapter
- [ ] Remove `TOOL_SERVICE_MAP` static map
- [ ] Remove `TOOL_DESCRIPTIONS` static map
- [ ] Remove `listTools()` method
- [ ] Remove `callTool()` method
- [ ] Keep only `METHOD_SERVICE_MAP` for JSON-RPC protocol mapping (inbound MCP clients)

#### P4.5 - Remove Agent Service Methods from moqui-mcp
- [ ] Remove `AgentServices.call#OpenAiChatCompletion` (now in moqui-ai)
- [ ] Remove `AgentServices.process#LLMRequest` (now in moqui-ai)
- [ ] Remove `AgentServices.run#AgentTaskTurn` (now in moqui-ai)
- [ ] Remove `AgentServices.poll#AgentQueue` (now in moqui-ai)
- [ ] Remove `AgentServices.call#McpToolWithDelegation` (replaced by generic dispatch)
- [ ] Remove `AgentServices.callback#CommunicationEvent` (now in moqui-ai)

#### P4.6 - Update SECA Configuration
- [ ] Edit `moqui-mcp/seca/Agent.secas.xml`
- [ ] Change rules to call `moqui.ai.AiServices.*` instead of moqui-mcp AgentServices
- [ ] Verify no SECA rules reference removed services

#### P4.7 - Remove Dead Data Files from moqui-mcp
- [ ] Delete `data/AgentData.xml` (moved to moqui-ai)
- [ ] Delete `data/AgentEnumData.xml` (moved to moqui-ai)
- [ ] Verify remaining data files (`McpPromptsData.xml`, `McpScreenDocsData.xml`, `McpSecuritySeedData.xml`) are still needed

#### P4.8 - Integration Test
- [ ] Start full Moqui runtime with both components
- [ ] Test: MCP client → moqui-mcp → moqui-ai → LLM → tool dispatch → moqui-mcp services
- [ ] Test: MCP screen browsing through agent
- [ ] Test: Entity queries through agent
- [ ] Test: Service invocations through agent
- [ ] Verify no cross-component errors in logs
- [ ] Verify no orphaned references to removed moqui-mcp services

---

### Phase 4 Milestone Checklist ✅

| Item | Verified? |
|------|-----------|
| moqui-mcp/component.xml has `<depends-on name="moqui-ai"/>` | ☐ |
| MCP tools registered in moqui-mcp/data/AiExposedServiceData.xml | ☐ |
| entity/AgentEntities.xml removed from moqui-mcp | ☐ |
| McpToolAdapter: TOOL_SERVICE_MAP removed | ☐ |
| McpToolAdapter: TOOL_DESCRIPTIONS removed | ☐ |
| McpToolAdapter: listTools() removed | ☐ |
| McpToolAdapter: callTool() removed | ☐ |
| McpToolAdapter: METHOD_SERVICE_MAP retained | ☐ |
| AgentServices methods removed from moqui-mcp | ☐ |
| SECA rules call moqui-ai services | ☐ |
| data/AgentData.xml removed | ☐ |
| data/AgentEnumData.xml removed | ☐ |
| End-to-end MCP client flow works | ☐ |
| No cross-component errors | ☐ |
| No orphaned service references | ☐ |

---

## Phase 5: Cleanup & Hardening

**Goal:** Clean, documented, testable two-component architecture.

### Tasks

#### P5.1 - Remove Dead Code from moqui-mcp
- [ ] Review `McpUtils.groovy` for unused methods after extraction
- [ ] Remove widget types no longer used
- [ ] Delete any remaining references to removed AgentServices methods
- [ ] Search for and remove any unused imports referencing agent code

#### P5.2 - Verify Demo Data
- [ ] Test all existing agent demo scenarios end-to-end
- [ ] Confirm screen rendering works
- [ ] Verify MARIA interactions still function
- [ ] Confirm prompt services work with demo data

#### P5.3 - Update Documentation

##### P5.3.1 - moqui-ai README.md
- [ ] Create `moqui-ai/README.md`:
  - Component purpose: LLM plumbing, tool processing, prompt service engine
  - Three-layer architecture explanation
  - Entity overview: `ProductStoreAiConfig`, `AiExposedService`
  - Service overview: LLM services, agent turn loop, prompt engine
  - How to expose a service as a tool (add `AiExposedService` seed data)
  - How to write a `type="prompt"` service
  - Dependencies

##### P5.3.2 - moqui-mcp README.md
- [ ] Update to show dependency on moqui-ai
- [ ] Clarify that LLM processing lives in moqui-ai
- [ ] Document MCP tool registration via `AiExposedService`

##### P5.3.3 - AGENTS.md
- [ ] Update architecture diagram to two-component structure
- [ ] Document the boundary between moqui-mcp (protocol) and moqui-ai (intelligence)
- [ ] Explain how tools are discovered from service definitions via `AiExposedService`

#### P5.4 - Add Test Coverage
- [ ] Create test structure under `moqui-ai/src/test/groovy/`
- [ ] Test: `ProductStoreAiConfig` CRUD
- [ ] Test: `AiExposedService` query with enabled filter
- [ ] Test: `buildJsonSchemaFromServiceParams()` produces correct schemas
- [ ] Test: `AiToolServices.find#Entity` with sample entity
- [ ] Test: `AiToolServices.invoke#Service` with sample service
- [ ] Test: `PromptServiceEngine` template rendering
- [ ] Test: prompt service end-to-end (mocked LLM)

#### P5.5 - Final Verification
- [ ] Clean build of both components: `gradle clean build`
- [ ] Full integration test covering all agent flows
- [ ] Verify moqui-ai has zero MCP-specific code
- [ ] Verify moqui-mcp has zero LLM client code
- [ ] Document any edge cases or known limitations

---

### Phase 5 Milestone Checklist ✅

| Item | Verified? |
|------|-----------|
| McpUtils.groovy dead code removed | ☐ |
| Unused widget types removed | ☐ |
| All agent demo scenarios pass | ☐ |
| Screen rendering works | ☐ |
| MARIA interactions work | ☐ |
| moqui-ai/README.md created | ☐ |
| moqui-mcp/README.md updated | ☐ |
| AGENTS.md reflects two-component architecture | ☐ |
| Tests: ProductStoreAiConfig CRUD | ☐ |
| Tests: AiExposedService queries | ☐ |
| Tests: JSON Schema derivation | ☐ |
| Tests: find#Entity service | ☐ |
| Tests: invoke#Service service | ☐ |
| Tests: PromptServiceEngine | ☐ |
| Clean build succeeds | ☐ |
| moqui-ai has zero MCP-specific code | ☐ |
| moqui-mcp has zero LLM client code | ☐ |

---

## Summary of Phases

| Phase | Layer | Key Deliverables |
|-------|-------|------------------|
| **Phase 1** | LLM Plumbing | Component scaffold, entities, `call#LlmChatCompletion`, SystemMessage async flow |
| **Phase 2** | Tool Processing | `AiExposedService`, `process#AgentTurn`, `find#Entity`, `invoke#Service`, schema auto-derivation |
| **Phase 3** | Prompt Service Engine | `PromptServiceEngine.groovy`, `type="prompt"` services callable via ServiceFacade |
| **Phase 4** | Refactor moqui-mcp | Dependency wiring, MCP tool registration, dead code removal, integration test |
| **Phase 5** | Cleanup & Hardening | Documentation, test coverage, final verification |

---

## Success Criteria (Final)

All of the following must be true:

1. ✅ **Clean separation**: moqui-ai has zero MCP-specific code; moqui-mcp has zero LLM client code
2. ✅ **Functional parity**: All existing agent behaviors work identically after extraction
3. ✅ **New capabilities**: Entity query and service invocation tools work via agent
4. ✅ **Prompt services**: `type="prompt"` services can be defined and called like any other service
5. ✅ **Component loads**: Both components load without errors in Moqui runtime
6. ✅ **No framework changes**: moqui-framework source is untouched
7. ✅ **Dependency direction**: moqui-ai → framework only; moqui-mcp → moqui-ai + framework
8. ✅ **Tool extensibility**: New components expose tools by adding `AiExposedService` seed data — no moqui-ai code changes, no duplicated metadata
