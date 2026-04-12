# Moqui-Pi Task List

Concrete actionable tasks derived from ROUGH_PLAN.md and PLAN.md, organized by development phase with milestone checklists.

---

## Phase 1: Foundation (Weeks 1-2)

**Objective:** Establish the core service entry point and basic tool infrastructure.

### Task 1.1: Service Entry Point (`MoquiPiServices`)

**Location:** `moqui-pi/services/MoquiPiServices.xml`

#### Subtasks
- [ ] Define service interface with `executePrompt(String prompt, Map parameters)` method
- [ ] Implement prompt parameter injection logic
- [ ] Create response structure: `{assistantMessage, toolCalls[], results[]}`
- [ ] Add error handling and status codes to responses
- [ ] Write unit tests for basic prompt execution

#### Acceptance Criteria
- ✅ Service accepts prompt text with optional parameters map
- ✅ Returns structured JSON-compatible response object
- ✅ Tool calls are tracked in response with execution order
- ✅ Errors return appropriate HTTP-like status codes (400, 500)

---

### Task 1.2: Content Entity Schema Extension

**Location:** `moqui-pi/entities/content/Content.xml`

#### Subtasks
- [ ] Add `contentHash` field (String(64)) for MD5/SHA checksums
- [ ] Add `vectorData` field (Long) to link vector embeddings
- [ ] Add `sessionContextId` field (Long) to link agent sessions
- [ ] Add computed fields for hash calculation on save
- [ ] Update entity XML with new field definitions

#### Acceptance Criteria
- ✅ New fields persist correctly in database
- ✅ ContentHash auto-calculates on create/update
- ✅ Existing Content entities remain compatible

---

### Task 1.3: Constrained GroovyShell Context (`MoquiShellContext`)

**Location:** `moqui-pi/components/MoquiShellContext.groovy`

#### Subtasks
- [ ] Create wrapper class for Delegator with controlled entity access
- [ ] Create wrapper class for Services with permission-checked method calls
- [ ] Implement Security wrapper using Moqui security primitives
- [ ] Add path-based access control (e.g., `/moqui-pi/` namespace)
- [ ] Write tests demonstrating constrained vs. unconstrained execution

#### Acceptance Criteria
- ✅ Delegator wrapper limits entity operations to allowed types
- ✅ Services wrapper throws exceptions for unauthorized calls
- ✅ Security wrapper provides `hasPermission()` method
- ✅ GroovyShell context receives only the wrapper objects (not raw delegator)

---

### Task 1.4: Basic Tools Implementation

**Location:** `moqui-pi/services/tools/`

#### Subtasks
- [ ] Implement `readContent(path, offset?, limit?)` tool
  - Read Content entity by path or ID
  - Support pagination via offset/limit parameters
  - Return content text or error on not found
  
- [ ] Implement `writeContent(path, content)` tool
  - Create or update Content with versioning
  - Generate and store content hash
  - Return new content ID and hash
  
- [ ] Implement `executeService(serviceName, params)` tool
  - Execute Moqui service within constrained context
  - Validate serviceName against allowlist
  - Return service result or exception

#### Acceptance Criteria
- ✅ All three tools execute successfully with valid inputs
- ✅ Tools return structured results compatible with LLM consumption
- ✅ Invalid paths/services return descriptive error messages
- ✅ writeContent creates new version (not overwrites) on update

---

### Phase 1 Milestone Checklist

Before moving to Phase 2, verify:

- [ ] `executePrompt()` service call works end-to-end
- [ ] Content entity has all Pi-specific fields added and tested
- [ ] MoquiShellContext limits access as expected (verified via test)
- [ ] All three basic tools callable from within a prompt execution
- [ ] Integration test: "Read /docs/README.md" returns content text

---

## Phase 2: Extension Framework (Weeks 3-4)

**Objective:** Implement ECA/SECA-based extension system for permission gates and audit logging.

### Task 2.1: SECAs for Tool/Prompt Interception

**Location:** `moqui-pi/seca/`

#### Subtasks
- [ ] Create `tool_call` SECA definition (`ToolCallSeca.xml`)
  - Pre-execution validation hook
  - Permission check logic (role-based)
  
- [ ] Create `prompt_input` SECA definition (`PromptInputSeca.xml`)
  - Audit logging of incoming prompts
  - Capture user, timestamp, prompt text, parameters
  
- [ ] Create `tool_result` SECA definition (`ToolResultSeca.xml`)
  - Post-execution result transformation
  - Optional redaction or filtering

#### Acceptance Criteria
- ✅ tool_call SECA blocks unauthorized service execution
- ✅ prompt_input SECA logs all incoming prompts to audit table
- ✅ tool_result SECA can modify results before returning to agent

---

### Task 2.2: ECAs for Content Change Reactions

**Location:** `moqui-pi/eca/`

#### Subtasks
- [ ] Create `Content.on_create` ECA (`ContentCreateEca.xml`)
  - Trigger session state notifications
  - Generate initial vector embedding
  
- [ ] Create `Content.on_update` ECA (`ContentUpdateEca.xml`)
  - Validate checksum hasn't changed unexpectedly
  - Trigger compaction if content exceeds threshold
  
- [ ] Create `Content.on_delete` ECA (`ContentDeleteEca.xml`)
  - Cleanup vector embeddings in OpenSearch
  - Update session references

#### Acceptance Criteria
- ✅ on_create ECA fires when new Content is saved via writeContent tool
- ✅ on_update ECA validates hash and triggers compaction service
- ✅ on_delete ECA removes associated vector data from OpenSearch

---

### Task 2.3: Extension Registration Service

**Location:** `moqui-pi/services/ExtensionService.xml`

#### Subtasks
- [ ] Implement dynamic registration API for extension points
- [ ] Support project-local extensions (`<project>/.moqui-pi/extensions/`)
- [ ] Support global extensions (via Moqui plugin mechanism)
- [ ] Add `listExtensions()` tool to enumerate registered hooks

#### Acceptance Criteria
- ✅ Extensions can be registered at runtime via service call
- ✅ Project-local extension directory is scanned on startup
- ✅ listExtensions returns all active SECAs and ECAs

---

### Task 2.4: Audit Trail Entity

**Location:** `moqui-pi/entities/AuditLog.xml`

#### Subtasks
- [ ] Define AuditLog entity with fields: id, timestamp, eventType, actor, payload
- [ ] Link audit events to Content entities when applicable
- [ ] Add indexing for common query patterns (by user, by date range)
- [ ] Implement `getAuditLogs(filters)` tool

#### Acceptance Criteria
- ✅ AuditLog stores all SECA-triggered events
- ✅ Queries filterable by actor, eventType, timestamp range
- ✅ getAuditLogs tool returns paginated results

---

### Phase 2 Milestone Checklist

Before moving to Phase 3, verify:

- [ ] tool_call SECA successfully blocks unauthorized users
- [ ] prompt_input SECA logs all prompts (check AuditLog table)
- [ ] Content.on_create ECA triggers on writeContent execution
- [ ] Extension registration service loads project-local extensions
- [ ] Integration test: Create content → verify audit log entry exists

---

## Phase 3: Vector Search Integration (Weeks 5-6)

**Objective:** Enable semantic search across Content entities using OpenSearch vectors.

### Task 3.1: Vector Embedding Service

**Location:** `moqui-pi/services/EmbeddingsService.xml`

#### Subtasks
- [ ] Integrate with OpenSearch vector plugin client
- [ ] Implement `generateEmbedding(String text)` method
- [ ] Store embeddings in Content.vectorData field (link to OS doc)
- [ ] Trigger embedding generation via Content.on_create/on_update ECA

#### Acceptance Criteria
- ✅ Text input produces consistent vector embeddings
- ✅ Embeddings persist in OpenSearch with entity metadata
- ✅ on_create ECA automatically generates embedding for new content

---

### Task 3.2: Semantic Search Tool

**Location:** `moqui-pi/services/tools/searchContent.xml`

#### Subtasks
- [ ] Implement `searchContent(query, limit?)` tool
  - Vector similarity search in OpenSearch
  - Return top N results with relevance scores
  
- [ ] Add hybrid search support (keyword + vector combination)
- [ ] Support content type filtering (e.g., only markdown files)

#### Acceptance Criteria
- ✅ Query returns relevant Content entities ranked by similarity
- ✅ RelevanceScore included in each result (0.0 - 1.0 range)
- ✅ limit parameter caps results correctly
- ✅ Hybrid search improves relevance for keyword-heavy queries

---

### Task 3.3: Context Injection Mechanism

**Location:** `moqui-pi/services/ContextService.xml`

#### Subtasks
- [ ] Analyze incoming prompt to extract key entities/terms
- [ ] Use vector search to find semantically related Content
- [ ] Inject relevant content into agent context automatically
- [ ] Add `contextInjection` flag to executePrompt parameters

#### Acceptance Criteria
- ✅ Prompt "What's in the financial report?" finds related financial documents
- ✅ Context injection adds found content to prompt without user request
- ✅ Disabled when contextInjection=false passed as parameter

---

### Phase 3 Milestone Checklist

Before moving to Phase 4, verify:

- [ ] EmbeddingsService generates vectors for all new Content entities
- [ ] searchContent tool returns results with relevance scores > 0.7
- [ ] Vector embedding generation completes in <50ms per entity
- [ ] Context injection adds relevant content when enabled
- [ ] Integration test: Search "API documentation" → finds API-related content

---

## Phase 4: Advanced Features (Weeks 7-8)

**Objective:** Implement compaction, session management, and advanced tool capabilities.

### Task 4.1: Compaction System

**Location:** `moqui-pi/services/CompactionService.xml`

#### Subtasks
- [ ] Implement conversation history summarization logic
- [ ] Store summary as separate Content entity linked to originals
- [ ] Trigger via ECA when session exceeds threshold (e.g., 50 messages)
- [ ] Add `getCompactHistory(sessionId)` tool for retrieving summaries

#### Acceptance Criteria
- ✅ Long conversations are summarized and original entries marked compacted
- ✅ Summary preserves key information (verified by test case)
- ✅ getCompactHistory returns condensed conversation tree

---

### Task 4.2: Session Management Integration

**Location:** `moqui-pi/entities/Session.xml`, `moqui-pi/services/SessionService.xml`

#### Subtasks
- [ ] Define Session entity with parent-child relationships (tree structure)
- [ ] Implement session forking and branching operations
- [ ] Add `navigateTree(sessionId, direction)` tool for tree navigation
- [ ] Link Content entities to sessions via sessionContextId

#### Acceptance Criteria
- ✅ Sessions form a navigable tree with parent/child links
- ✅ navigateTool moves context between branches correctly
- ✅ Content created in session is linked and queryable by sessionId

---

### Task 4.3: Advanced Tool Set

**Location:** `moqui-pi/services/tools/`

#### Subtasks
- [ ] Implement `editContent(path, oldText, newText)` tool
  - In-place editing with exact text replacement
  - Version increment on successful edit
  
- [ ] Implement `listTools()` tool
  - Enumerate all available tools with descriptions
  - Include TypeBox schema for each tool parameter set
  
- [ ] Implement `getSessionState(sessionId?)` tool
  - Access current session context and history count
  - Return tree position if navigating

#### Acceptance Criteria
- ✅ editContent performs exact text replacement (no full rewrite)
- ✅ listTools returns complete inventory with schemas
- ✅ getSessionState returns accurate session metrics

---

### Phase 4 Milestone Checklist

Before considering release candidate, verify:

- [ ] CompactionService summarizes conversations without data loss
- [ ] Session tree supports branching and navigation
- [ ] editContent tool performs precise in-place edits
- [ ] listTools returns all tools from Phases 1-4
- [ ] Integration test: Edit file → navigate session → view compact history

---

## Release Candidate Checklist (End of Week 8)

### Functional Verification
- [ ] executePrompt() works with parameter injection
- [ ] All Phase 1-4 tools callable and returning expected results
- [ ] SECAs intercept tool calls for permission validation
- [ ] ECAs trigger on Content entity changes
- [ ] Vector search returns relevant results in <500ms

### Non-Functional Verification
- [ ] Tool execution latency averages <200ms (excluding external calls)
- [ ] Embedding generation completes in <50ms per entity
- [ ] System handles 1M+ Content entities without degradation

### Documentation
- [ ] README.md with installation and usage instructions
- [ ] API documentation for all services and tools
- [ ] Migration guide from Pi-Mono concepts to Moqui-Pi implementation

---

## Dependencies Tracker

| Task | Depends On | Blocked By |
|------|------------|------------|
| 1.2 Content Entity Schema | None | None |
| 1.3 MoquiShellContext | 1.2 | None |
| 1.4 Basic Tools | 1.2, 1.3 | None |
| 2.1 SECAs | 1.1 | None |
| 2.2 ECAs | 1.2, 2.1 | None |
| 2.3 Extension Service | 2.1, 2.2 | None |
| 3.1 EmbeddingsService | 1.2, 2.2 (on_create ECA) | OpenSearch Vector Plugin installed |
| 3.2 Semantic Search Tool | 3.1 | None |
| 3.3 Context Injection | 3.2 | None |
| 4.1 CompactionSystem | 2.2 (trigger), 3.1 | None |
| 4.2 Session Management | 1.2 | None |
| 4.3 Advanced Tools | 1.4, 4.2 | None |

---

## Notes for Developers

- **Entity changes**: All entity modifications should go through `moqui-pi/entities/` directory
- **Service conventions**: Service names follow `moxi.pi.*` namespace convention
- **Tool naming**: Tools use camelCase (`readContent`, not `read_content`)
- **Extension points**: SECAs for pre/post execution hooks, ECAs for entity change reactions

---

*Task List Version: 0.1*  
*Last Updated: 2026-04-12*
