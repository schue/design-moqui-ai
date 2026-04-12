# Moqui Pi Component Development Plan

## Executive Summary

This plan outlines the development of `moqui-pi`, a Moqui component that integrates pi-mono's agent capabilities into the Moqui ERP environment. Unlike the previous MCP effort, this approach uses Moqui's native primitives (SECAs, ECAs, GroovyShell) to create a constrained execution context where AI agents can safely interact with screens, services, and entities while respecting security boundaries.

---

## Core Architecture Mapping Table

| Pi-Mono Concept | Moqui Implementation | Description |
|-----------------|---------------------|-------------|
| **AgentSession** | `PiSession` entity + GroovyShell context | Session state persisted in Moqui Content; execution context with scoped access to services, entities, and screens |
| **Tools (read/bash/edit/write)** | Custom Pi Tools via Extension API | Register tools as pi extension that delegate to Moqui Screen/Service framework |
| **Extensions** | SECAs + ECAs on Content entity | Permission gates via SECA interceptors; compaction triggers via ECA listeners |
| **Prompts/Skills** | `PiPrompt` / `PiSkill` entities (Content subtype) | Plain English business logic stored as Moqui Content with parameterized execution |
| **System Prompt** | Screen-based system context | Dynamic prompt injection from screen state and user role metadata |
| **Compaction** | ECA on Content entity changes | Trigger session compaction when content history exceeds threshold |
| **Session Tree** | `PiSessionEntry` table with parent-child links | Moqui entity model for branching conversations (id, parentId, message) |
| **Model Registry** | `PiConfig` entity + Service API | Configurable models per user/tenant; runtime API key management |
| **Event Bus** | Moqui Notification system | Extension communication via Moqui notifications and callbacks |

---

## Phased Development Approach

### Phase 1: Foundation (Week 1-2)
**Goal:** Establish core entities, services, and GroovyShell execution context.

#### Deliverables:
1. **Entity Model**: `PiSession`, `PiSessionEntry`, `PiConfig` tables in `entity/`
2. **Core Services**: Service definitions for session management, config access, model selection
3. **GroovyShell Context Object**: Create constrained `MoquiContext` object exposing:
   - `screen()` - Screen execution with role-based access control
   - `service()` - Direct service invocation with parameter binding
   - `entity()` - Entity CRUD operations with user security context
4. **Basic Extension Skeleton**: TypeScript extension file structure in `.pi/extensions/`

#### Acceptance Criteria:
- [ ] Session can be created, persisted, and retrieved via Moqui services
- [ ] GroovyShell executes with constrained access (no arbitrary code execution)
- [ ] Security context properly inherited from logged-in user

---

### Phase 2: Screen Integration (Week 3-4)
**Goal:** Enable agents to browse and execute screens with security enforcement.

#### Deliverables:
1. **Screen Tool**: `moqui_screen_browse(path, renderMode)` - Navigate screen hierarchy
2. **Screen Action Tool**: `moqui_screen_action(path, action, params)` - Execute transitions
3. **MARIA Transform Integration**: Reuse MARIA accessibility tree format from moqui-mcp
4. **Artifact Security Enforcement**: SECA interceptors on screen execution to log/audit agent actions

#### Acceptance Criteria:
- [ ] Agent can list available screens via tool call
- [ ] Agent can execute a screen and receive structured output (MARIA or compact mode)
- [ ] Agent actions respect user role permissions (RBAC enforcement verified)
5. **Wiki Documentation**: `wiki/screen-integration.md` with examples

---

### Phase 3: Content & Prompts (Week 5)
**Goal:** Store prompts and skills as Moqui Content; enable plain English business logic.

#### Deliverables:
1. **PiPrompt Entity**: Extends Content; stores prompt templates with parameters
2. **PiSkill Entity**: Extends Content; stores skill definitions for domain-specific instructions
3. **Service Engine Integration**: Prompts execute as service engines (similar to Moqui service actions)
4. **Parameter Binding**: Tool parameters map to prompt template variables

#### Acceptance Criteria:
- [ ] Prompts can be created, stored, and executed via tool calls
- [ ] Parameters are validated and bound correctly
- [ ] Skills provide context injection into prompts

---

### Phase 4: Extension Framework (Week 6)
**Goal:** Implement permission gates and audit logging via Moqui ECA/SECA framework.

#### Deliverables:
1. **SECA Interceptors**:
   - Permission gate on tool service calls (`before` trigger)
   - Audit logging on prompt execution (`after` trigger)
2. **ECA Triggers**:
   - Compaction trigger when `PiSessionEntry` count exceeds threshold
   - Session state notification on content changes
3. **Extension API Wrapper**: TypeScript extension that exposes SECA/ECA hooks

#### Acceptance Criteria:
- [ ] Tools can be blocked based on user role/permission
- [ ] Audit trail captured for all agent actions
- [ ] Compaction triggered automatically when history exceeds configured limit

---

### Phase 5: OpenSearch Vector Search (Week 7)
**Goal:** Enable vectorized search across Moqui entities and Content.

#### Deliverables:
1. **OpenSearch Integration**: Configure Moqui's OpenSearch connector for Pi content
2. **Vector Embedding Service**: Generate embeddings for `PiPrompt`, `PiSkill`, screen narratives
3. **Similarity Search Tool**: `moqui_search_similar(query, limit)` - Find similar prompts/content

#### Acceptance Criteria:
- [ ] Prompts/skills can be searched semantically via natural language query
- [ ] Results ranked by similarity score with configurable limit

---

### Phase 6: Testing & Polish (Week 8)
**Goal:** Integrate all components; add documentation and examples.

#### Deliverables:
1. **Integration Tests**: End-to-end test scenarios covering common workflows
2. **Wiki Documentation**: Complete wiki directory with architecture, usage, and reference docs
3. **Example Prompts/Skills**: Sample content demonstrating capabilities
4. **Performance Baseline**: Token cost and latency measurements

#### Acceptance Criteria:
- [ ] Full workflow tested: session creation → screen browsing → action execution → compaction
- [ ] Documentation sufficient for new developer to understand architecture
- [ ] Example prompts/skills working end-to-end

---

## Key Technical Decisions

### 1. GroovyShell vs Direct Service Calls
**Decision:** Use constrained GroovyShell context with `MoquiContext` object wrapper.

**Rationale:** Provides controlled execution environment where agents can access services, entities, and screens through a unified API while security boundaries are enforced by Moqui's runtime.

### 2. Content Entity for Prompts/Skills
**Decision:** Extend Moqui Content entity rather than creating standalone tables.

**Rationale:** Leverages existing content management (versions, attachments, workflow) that Moqui developers already know; enables reuse of content search and filtering.

### 3. SECA/ECA for Extensions vs Custom Infrastructure
**Decision:** Use native ECA/SECA framework instead of building new extension infrastructure.

**Rationale:** Reduces learning curve; Moqui developers familiar with ECAs can immediately understand how permission gates and compaction triggers work without introducing new abstractions.

### 4. MARIA Format Reuse
**Decision:** Reuse MARIA accessibility tree format from moqui-mcp for screen representation.

**Rationale:** Proven semantic model that LLMs naturally understand; avoids reinventing screen-to-LLM translation layer.

### 5. Session Tree Model
**Decision:** Use `id`/`parentId` linked list pattern (same as pi-mono session tree).

**Rationale:** Enables branching and navigation patterns familiar from pi-mono while using simple Moqui entity relationships.

---

## Dependencies & Integrations

### Internal Dependencies
| Component | Dependency | Purpose |
|-----------|------------|---------|
| `moqui-pi` core | `moqui-framework` runtime | Base platform for services, entities, screens |
| Screen tools | `moqui-mcp` MARIA transform | Reuse accessibility tree serialization logic |
| Vector search | Moqui OpenSearch connector | Semantic search across content and entities |

### External Dependencies
| Component | Dependency | Purpose |
|-----------|------------|---------|
| pi extension | `@mariozechner/pi-coding-agent` SDK | Extension API for tool registration, event handling |
| Model provider | Anthropic/OpenAI (configurable) | LLM backend via Moqui service configuration |

### Integration Points
1. **Moqui Security**: User role → artifact authorization → tool permission gates
2. **Moqui Notifications**: Session state changes → ECA triggers → compaction/notification
3. **OpenSearch Indexer**: Content entities → vector embeddings → similarity search
4. **Screen Framework**: Screen path → render mode (MARIA/compact) → structured output

---

## Success Criteria

### Functional
- [ ] Agent can browse screen hierarchy and execute actions without human intervention
- [ ] Prompts stored as Moqui Content can be executed with parameter binding
- [ ] Security context properly enforced: agents see only what their user role permits
- [ ] Session compaction triggers automatically when history threshold exceeded
- [ ] Vector search returns semantically similar prompts/content

### Non-Functional
- **Latency**: Screen browse response < 500ms; action execution < 2s
- **Token Cost**: MARIA output uses < 50% tokens compared to full HTML representation
- **Security**: GroovyShell context prevents arbitrary code outside allowed services/entities/screens
- **Extensibility**: New tools can be added via SECA/ECA without modifying core code

---

## Wiki Directory Structure (Research & References)

The `wiki/` directory will contain research notes and subproject references:

```
wiki/
├── architecture.md          # High-level system design document
├── screen-integration.md    # Screen tool implementation details
├── security-model.md        # RBAC enforcement for agents
├── groovyshell-context.md   # MoquiContext object API reference
├── content-prompt-skill.md  # PiPrompt/PiSkill entity definitions
├── eca-seca-patterns.md     # ECA/SECA interceptor patterns used
├── opensearch-vector.md     # Vector embedding configuration guide
└── references/
    ├── moqui-mcp-notes.md   # Learnings from previous MCP effort
    └── pi-mono-sdk-notes.md  # SDK integration notes
```

---

## Appendix: Component Directory Structure

```
moqui-pi/
├── entity/                  # PiSession, PiSessionEntry, PiConfig, PiPrompt, PiSkill
├── service/                 # Core services (session mgmt, config, model selection)
├── screen/                  # Agent-facing screens for debugging/inspection
├── data/                    # Initial data/configurations
├── src/main/groovy/         # GroovyShell context wrapper implementation
├── .pi/extensions/          # pi-mono extension files (TypeScript)
│   └── moqui-pi-extension.ts
└── wiki/                    # Research and reference documentation (see above)
```

---

*Document Version: 1.0*  
*Last Updated: 2026-04-12*  
*Status: Draft for review*
