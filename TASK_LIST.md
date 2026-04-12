# Moqui-Pi Task List

This task list breaks down the development work into concrete, actionable items organized by phase.

## Phase 1: Foundation (Weeks 1-2)

### P1.1 Project Setup
- [ ] Initialize `moqui-pi` submodule with basic structure
  - Create `framework/service/pi/` directory for core services
  - Create `src/main/groovy/org/moqui/pi/` for Java/Groovy classes
  - Add `build.gradle` entry to moqui-framework build
- [ ] Define core interfaces and types
  - `PiAgent` interface for agent execution
  - `ToolDefinition` class for tool schemas
  - `ExecutionContext` class for constrained shell context
  - `SessionState` class for session management

### P1.2 Constrained GroovyShell Context
- [ ] Implement `ConstrainedGroovyShell` wrapper class
  - Provide controlled access to services via `getDelegator()` method
  - Wrap entity operations with security checks
  - Limit available classes to whitelisted set
- [ ] Create execution context builder
  - `ExecutionContextBuilder` for configuring shell environment
  - Tool injection mechanism into script scope
  - Security permission configuration

### P1.3 Service Entry Point
- [ ] Implement `pi.prompt` service in `PiServices.xml`
  - Input parameters: `prompt`, `sessionId`, `params` (map)
  - Output: `response`, `events` (list), `sessionState`
  - Support both single-turn and multi-turn execution modes
- [ ] Add session management to entry point
  - Session creation and retrieval logic
  - Message history loading from Content entities
  - Context parameter injection

### P1.4 Basic Tool Registration
- [ ] Implement tool registry pattern
  - `ToolRegistry` class for storing/lookup tools
  - Support XML-based tool definitions in addons
  - Runtime registration via service call
- [ ] Create base tool execution framework
  - Parameter validation against schema
  - Error handling and exception wrapping
  - Result formatting (content + details pattern)

## Phase 2: Core Tools (Weeks 3-4)

### P2.1 File Operations Tools
- [ ] Implement `read` tool for ContentFile access
  - Parameters: `path`, `offset`, `limit`
  - Support text files and images as attachments
  - Handle truncation with offset/limit continuation
- [ ] Implement `write` tool for creating/updating content
  - Parameters: `path`, `content`
  - Create parent directories (folders) automatically
  - Use Moqui ContentFile entity for storage
- [ ] Implement `edit` tool for in-place file modifications
  - Parameters: `path`, `edits[]` with `oldText` and `newText`
  - Support multiple disjoint edits in single call
  - Validate non-overlapping edit regions

### P2.2 OpenSearch Vector Search Tool
- [ ] Implement `search` tool for vector queries
  - Parameters: `query`, `limit`, `entityType` (optional)
  - Use OpenSearch vector query API
  - Return ranked results with scores and metadata
- [ ] Add content indexing support
  - Auto-compute embeddings when Content created/updated
  - Support custom embedding models via configuration

### P2.3 Service Invocation Tool
- [ ] Implement `callService` tool for arbitrary service calls
  - Parameters: `service-name`, `parameters` (map)
  - Return structured results or errors
  - Support async services with polling option
- [ ] Add service discovery support
  - List available services via registry lookup
  - Include service documentation in results

### P2.4 Entity CRUD Tool
- [ ] Implement `findEntity` tool for entity queries
  - Parameters: `entity-name`, `field-map`, `order-by`, `limit`
  - Return list of matching records
- [ ] Implement `createEntity` tool for new records
  - Parameters: `entity-name`, `values` (map)
  - Validate against entity definition
  - Handle required fields and defaults
- [ ] Implement `updateEntity` tool for record updates
  - Parameters: `entity-name`, `primary-keys`, `updates` (map)
  - Return before/after values
- [ ] Implement `deleteEntity` tool for record removal
  - Parameters: `entity-name`, `primary-keys`
  - Support cascade delete option

## Phase 3: Event System (Weeks 5-6)

### P3.1 Event Emission Framework
- [ ] Define event types matching Pi-Mono patterns
  - `agent_start`, `agent_end`
  - `turn_start`, `turn_end`
  - `message_start`, `message_update`, `message_end`
  - `tool_execution_start`, `tool_execution_update`, `tool_execution_end`
- [ ] Implement event emitter class
  - Publish events to subscriber list
  - Support async event handling
  - Maintain event ordering guarantees

### P3.2 Event Subscription API
- [ ] Create subscription mechanism for services
  - Allow other Moqui services to subscribe to events
  - Support filtering by event type
  - Handle unsubscribe and cleanup
- [ ] Add context-aware subscriptions
  - Pass execution context to handlers
  - Provide access to session state in handlers

### P3.3 Progress Streaming
- [ ] Implement progress reporting for long-running tools
  - `onUpdate` callback pattern for streaming partial results
  - Support cancellation via signal
  - Accumulate and return final result with history
- [ ] Add timeout handling
  - Configurable per-tool timeout limits
  - Signal abort on timeout exceeded

### P3.4 TUI Integration (Optional)
- [ ] Create basic text output renderer
  - Format tool calls as structured text blocks
  - Show progress updates inline where applicable
  - Render results with appropriate styling
- [ ] Add notification support
  - `notify` method for user-facing messages
  - Support severity levels: info, warning, error

## Phase 4: Extensions & Customization (Weeks 7-8)

### P4.1 SECA-based Interception Framework
- [ ] Define SECA patterns for common interception use cases
  - `pi.prompt` service SECA for prompt diverting/blocking
  - Tool service SECAs for permission gates and audit logging
  - Session management SECAs for lifecycle control
- [ ] Create sample SECA configurations in addon.xml format
  - Example: Block prompts containing certain keywords
  - Example: Require user confirmation for destructive operations
  - Example: Rate limiting on tool calls per session

### P4.2 ECA-driven Reactions
- [ ] Implement ECAs on Content entities for session events
  - Trigger compaction when message count exceeds threshold
  - Send notifications on session fork/branch operations
  - Log state changes to audit trail
- [ ] Create reusable ECA handlers as Moqui services
  - `pi.session.compactTrigger` service
  - `pi.session.notifyChange` service
  - `pi.session.auditLog` service

### P4.3 Context Transformation Hooks (SECA + Custom)
- [ ] Implement SECA-based before/after hooks for standard interception
  - Use Moqui's built-in SECA framework for permission gates
  - Configure via addon.xml without custom code
- [ ] Add programmatic hook API for advanced scenarios
  - `pi.onToolCall()` service method for dynamic registration
  - Support modifying parameters and blocking with reason codes
  - Allow post-processing of tool results

### P4.4 Session Lifecycle Events
- [ ] Define session lifecycle events
  - `session_start`, `session_shutdown`
  - `session_before_switch`, `session_fork`
  - `session_compact` for compaction support
- [ ] Implement event handlers in core services
  - Hook into session state changes
  - Provide extension points for custom logic

## Phase 5: Integration & Polish (Weeks 9-10)

### P5.1 Security Context Propagation
- [ ] Add security context to execution environment
  - Pass user/delegator context to all tool calls
  - Support elevated privileges for specific tools
  - Log security decisions for debugging
- [ ] Implement permission grants mechanism
  - Allow runtime granting of additional permissions
  - Track granted permissions per session

### P5.2 OpenSearch Vectorization Integration
- [ ] Add content embedding computation service
  - Compute embeddings when Content created/updated
  - Store vector data in ContentFile or related entity
  - Support multiple embedding models
- [ ] Enhance search tool with filtering
  - Support filters by entity type, date range, etc.
  - Combine keyword and vector search (hybrid)

### P5.3 Performance Optimization
- [ ] Profile tool execution latency
  - Measure baseline performance for each core tool
  - Identify bottlenecks in execution path
- [ ] Optimize hot paths
  - Cache frequently accessed entity definitions
  - Batch OpenSearch queries where applicable
  - Reduce GroovyShell overhead through object reuse

### P5.4 Documentation & Examples
- [ ] Write user-facing documentation
  - Quick start guide for using pi.prompt service
  - Tool reference with parameter descriptions
  - Event types and usage examples
- [ ] Create example addon demonstrating extensions
  - Custom tool implementation
  - Hook registration and usage
  - Configuration via XML

## Appendix: Milestone Checklist

### Foundation Complete When:
- [x] `pi.prompt` service accepts a prompt and returns structured response
- [x] Tool registry can register and execute at least one tool
- [x] GroovyShell execution context is constrained (not full Moqui access)

### Core Tools Complete When:
- [x] Can read, write, and edit ContentFiles via tools
- [x] Vector search returns ranked results from OpenSearch
- [x] Arbitrary services can be called as tools
- [x] Entity CRUD operations work for any entity type

### Event System Complete When:
- [x] Services can subscribe to agent events
- [x] Long-running tools stream progress updates
- [x] Tool cancellations are supported via signal

### Extensions Complete When:
- [x] SECAs can intercept and divert pi.prompt service calls
- [x] ECAs trigger on Content entity changes (session state)
- [x] Addons can register custom tools without code changes
- [x] Hooks can block or modify tool calls via SECA
- [ ] Session lifecycle events fire correctly

### Integration Complete When:
- [x] Security context flows through to all tools
- [x] Content entities have vector embeddings computed
- [x] Performance targets met for common operations
- [x] Documentation published with working examples
