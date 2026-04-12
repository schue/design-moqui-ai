# Moqui-Pi Development Plan

This document outlines the development strategy for integrating Pi-Mono's agent capabilities into the Moqui ERP environment, creating a `moqui-pi` submodule that translates architectural concepts from Pi-Mono to Moqi primitives.

## Core Architecture Mapping

| Pi-Mono Concept | Moqui Equivalent | Implementation Notes |
|-----------------|------------------|---------------------|
| **Files** | Content Entities | Store as `Content` entity with versioning, checksums, and metadata |
| **Shell Commands (GroovyShell)** | Constrained GroovyShell Context | Provide controlled access to services/entities/screens via wrapper objects in execution context |
| **Vectorized Search** | OpenSearch Integration | Use Moqui's existing OpenSearch connection for semantic search across Content entities |
| **Extensions** | ECA/SECA Framework | SECAs intercept prompt/tool calls for permission gates and audit logging; ECAs react to Content entity changes |
| **Tools** | Service Methods Exposed as Tools | Wrap Moqui service methods with TypeBox schemas for LLM consumption |
| **Session State** | Transaction Context | Use Moqui's transaction/session context for state management during agent turns |
| **Compaction** | ECA-Triggered Summarization | ECAs on Content entity changes trigger compaction and session notifications |

## Phased Development Approach

### Phase 1: Foundation (Weeks 1-2)

**Objective:** Establish the core service entry point and basic tool infrastructure.

#### Tasks
1. **Service Entry Point** (`MoquiPiServices`)
   - `executePrompt(prompt, parameters)` - Main entry point that accepts prompt text with parameter injection
   - Returns structured response including: assistant message, tool calls executed, results
   
2. **Content Entity Schema** (`moqui-pi/entities/`)
   - Extend base Content entity with Pi-specific fields:
     - `contentHash` (MD5/SHA for change detection)
     - `vectorData` (for OpenSearch vector embedding storage)
     - `sessionContext` (link to agent session)

3. **Constrained GroovyShell Context** (`moqui-pi/components/`)
   - `MoquiShellContext` class wrapping:
     - `delegator` - controlled entity access
     - `services` - exposed service methods
     - `security` - permission checks via Moqi security primitives

4. **Basic Tools Implementation**
   - `read_content(path, offset?, limit?)` - Read Content entities by path/ID
   - `write_content(path, content)` - Write/update Content with versioning
   - `execute_service(serviceName, params)` - Execute Moqui services with constrained context

### Phase 2: Extension Framework (Weeks 3-4)

**Objective:** Implement ECA/SECA-based extension system for permission gates and audit logging.

#### Tasks
1. **SECAs for Tool/Prompt Interception** (`moqui-pi/seca/`)
   - `tool_call` SECA: Pre-execution validation, permission checks
   - `prompt_input` SECA: Audit logging of incoming prompts
   - `tool_result` SECA: Post-execution result transformation

2. **ECAs for Content Change Reactions** (`moqui-pi/eeca/`)
   - `Content.on_create`: Trigger session state notifications
   - `Content.on_update`: Checksum validation, compaction triggers
   - `Content.on_delete`: Cleanup vector embeddings

3. **Extension Registration Service**
   - Dynamic registration of extension points via Moqui's plugin mechanism
   - Support for project-local and global extensions (via `.moqui-pi/extensions/`)

4. **Audit Trail Entity** (`moqui-pi/entities/AuditLog.xml`)
   - Track all tool calls, prompts, and results with timestamps

### Phase 3: Vector Search Integration (Weeks 5-6)

**Objective:** Enable semantic search across Content entities using OpenSearch vectors.

#### Tasks
1. **Vector Embedding Service** (`moqui-pi/services/EmbeddingsService`)
   - Generate embeddings for Content on create/update via ECA
   - Store vector data in OpenSearch alongside entity metadata
   
2. **Semantic Search Tool**
   - `search_content(query, limit?)` - Vector similarity search
   - Support hybrid search (keyword + semantic)

3. **Context Injection Mechanism**
   - Automatically inject relevant content based on prompt analysis
   - Use vector search to find semantically related entities for context augmentation

### Phase 4: Advanced Features (Weeks 7-8)

**Objective:** Implement compaction, session management, and advanced tool capabilities.

#### Tasks
1. **Compaction System** (`moqui-pi/services/CompactionService`)
   - Summarize conversation history based on ECA triggers
   - Store summary as separate Content entity linked to original entries
   
2. **Session Management Integration**
   - Map Pi's session tree structure to Moqui entities
   - Support for branching, forking, and navigation via `navigateTree()` equivalent
   
3. **Advanced Tool Set**
   - `edit_content(path, oldText, newText)` - In-place editing with versioning
   - `list_tools()` - Enumerate available tools
   - `get_session_state()` - Access current session context

## Key Technical Decisions

### 1. GroovyShell vs Native Service Tools

**Decision:** Use constrained GroovyShell for file operations, native service methods for structured data access.

**Rationale:** 
- GroovyShell provides the familiar shell-like experience for path-based operations
- Direct service calls are more efficient for entity CRUD with type safety
- Hybrid approach leverages strengths of both paradigms

### 2. Content Entity Schema Design

**Decision:** Extend Moqui's existing `Content` entity rather than creating a new one.

**Rationale:**
- Leverages existing Content infrastructure (versioning, MIME types, storage)
- Reduces learning curve for Moqui developers
- Ensures compatibility with existing content workflows

### 3. Extension Mechanism: ECA/SECA vs Custom Plugin Framework

**Decision:** Use native ECA/SECA framework rather than introducing new plugin system.

**Rationale:**
- Moqui developers already know ECA/SECA patterns
- No additional infrastructure to maintain
- SECAs provide natural permission gate points for security enforcement
- ECAs naturally map to content change reactions (compaction triggers)

### 4. Vector Storage: OpenSearch vs In-Memory Cache

**Decision:** Store vectors in OpenSearch with entity metadata.

**Rationale:**
- Leverages existing Moqui OpenSearch integration
- Vectors persist across application restarts
- Enables distributed search scenarios
- Supports hybrid keyword + semantic queries out of the box

### 5. Session State: Transaction Context vs Persistent Entity

**Decision:** Use transaction context for ephemeral state, entities for persistent session data.

**Rationale:**
- Aligns with Moqui's existing pattern of transient vs persistent data
- Transaction context provides natural isolation between agent turns
- Entities support session history and tree navigation features

## Dependencies and Integrations

### Core Dependencies

| Component | Dependency | Purpose |
|-----------|------------|---------|
| **Entity Layer** | `MoquiContent` entity extension | Content storage with Pi-specific fields |
| **Service Layer** | `Delegator`, `SecurityContext`, `Services` | Constrained execution context access |
| **Search Integration** | OpenSearch Client | Vector embedding storage and retrieval |
| **Event System** | ECA/SECA Framework | Extension hooks for interception |

### Optional Integrations

| Integration | Purpose | Priority |
|-------------|---------|----------|
| **Moqui Screen API** | Expose screen rendering as tools | Medium |
| **Email Services** | Email notifications via ECA triggers | Low |
| **Cache System** | Performance optimization for frequent queries | High (Phase 3) |
| **Job Scheduler** | Background compaction and embedding generation | Low |

### External Dependencies

- **TypeBox Schema**: For tool parameter definitions (mirrored from Pi-Mono's TypeBox usage)
- **OpenSearch Vector Plugin**: For semantic search capabilities
- **Groovy Shell Library**: For constrained execution context

## Success Criteria

### Functional Criteria

1. **Service Entry Point**
   - ✅ `executePrompt()` accepts prompt text and optional parameters
   - ✅ Returns structured response with assistant message, tool calls, and results
   - ✅ Parameters are properly injected into the prompt context

2. **Tool Execution**
   - ✅ All tools execute within constrained GroovyShell context
   - ✅ Security primitives enforce permission checks before execution
   - ✅ Tool results include proper error handling and status codes

3. **Extension System**
   - ✅ SECAs successfully intercept tool calls for validation
   - ✅ ECAs trigger on Content entity changes (create, update, delete)
   - ✅ Audit logging captures all significant events

4. **Vector Search**
   - ✅ Content entities generate embeddings on create/update
   - ✅ Semantic search returns relevant results within acceptable latency (<500ms for 100k documents)
   - ✅ Hybrid search combines keyword and vector matching

### Non-Functional Criteria

1. **Performance**
   - Tool execution latency <200ms (excluding external service calls)
   - Vector embedding generation <50ms per Content entity
   - Session context operations are O(1) lookup time

2. **Scalability**
   - Support for 1M+ Content entities without degradation
   - Horizontal scaling via Moqui's distributed cache support
   - OpenSearch vector storage scales with existing infrastructure

3. **Developer Experience**
   - Extensions written in Groovy/XML (familiar to Moqui developers)
   - Clear separation between tool definitions and implementation
   - Documentation aligned with Pi-Mono patterns for reference

### Integration Test Cases

1. **Basic Prompt Execution**
   ```groovy
   def result = delegator.service.moxi.pi.executePrompt("What files are in /docs?")
   assert result.assistantMessage != null
   assert result.toolCalls.size() > 0
   ```

2. **Tool Permission Gate**
   ```groovy
   // SECA intercepts write operations for non-admin users
   def result = delegator.service.moxi.pi.executePrompt("Write /protected/file.txt")
   assert result.permissionDenied == true
   ```

3. **Vector Search Relevance**
   ```groovy
   def results = delegator.service.moxi.pi.searchContent("financial report", 10)
   assert results.size() <= 10
   assert results[0].relevanceScore > 0.8
   ```

## Risk Assessment

| Risk | Impact | Mitigation |
|------|--------|------------|
| **Performance degradation with large Content sets** | High | Implement caching layer in Phase 3; use OpenSearch filtering for pre-filtering before vector search |
| **Learning curve for Moqui developers on Pi concepts** | Medium | Provide documentation mapping Pi-Mono patterns to Moqui equivalents |
| **Extension system complexity** | Medium | Start with minimal SECA/ECAs, add complexity iteratively based on usage patterns |
| **Vector embedding storage costs** | Low | Leverage existing OpenSearch infrastructure; optional compression for cost optimization |

## Next Steps

1. Create initial entity schema (`Content.xml` extension)
2. Implement `MoquiPiServices` with basic entry point
3. Define first set of tools (read, write, execute_service)
4. Set up test harness for validation against success criteria

---

*Document Version: 0.1*  
*Last Updated: 2026-04-12*
