# Moqui-Pi Development Plan

## Overview

This document outlines the strategy for creating a Moqui submodule (`moqui-pi`) that translates Pi-Mono's architectural concepts into the Moqui ERP environment. The goal is to provide an AI agent runtime within Moqui that leverages Moqui's native capabilities while maintaining compatibility with Pi's core patterns.

## Core Architecture Mapping

| Pi-Mono Concept | Moqui Equivalent |
|-----------------|------------------|
| Files | Moqui Content entities (DbResource, DbResourceFile) |
| Shell commands | GroovyShell with constrained execution context |
| Vector search | OpenSearch integration |
| Security primitives | Moqui security/delegator |
| Tool calling | Moqui services as tools |
| Agent state | Moqui session + Content entities |
| Extensions | **SECA** (service interception) + **ECA** (entity reactions) + Addons |

## Development Strategy

### Phase 1: Foundation (Week 1-2)
Establish the core infrastructure that enables Pi-style agent execution within Moqui.

**Objectives:**
- Define the constrained GroovyShell execution context
- Create the core service entry point for prompt processing
- Establish basic tool registration and invocation mechanism
- Set up session state management using Moqui's existing patterns

### Phase 2: Core Tools (Week 3-4)
Implement the essential tools that map Pi-Mono capabilities to Moqui services.

**Objectives:**
- File operations via Content entities (`read`, `write`, `edit`)
- OpenSearch vector search tool
- Service invocation tool for calling arbitrary Moqui services
- Entity CRUD operations tool

### Phase 3: Event System (Week 5-6)
Build the event streaming infrastructure that enables responsive agent feedback.

**Objectives:**
- Implement event emission and subscription pattern
- Create UI integration points for TUI-style output
- Support async/await patterns in tool execution
- Enable progress streaming from long-running operations

### Phase 4: Extensions & Customization (Week 7-8)
Add extensibility features that leverage Moqui's native ECA/SECA framework alongside addon-based extensions.

**Rationale**: Unlike Pi-Mono's TypeScript extension system, moqui-pi can use Moqui's existing event-driven architecture:
- **SECAs** intercept service calls (e.g., `pi.prompt`) before execution - perfect for permission gates, prompt filtering, audit logging
- **ECAs** react to entity changes (Content/DbResource) - ideal for compaction triggers, notifications on session state changes
- This reduces new infrastructure and uses patterns Moqui developers already know

**Objectives:**
- **SECA-based interception**: Register SECAs on `pi.prompt` and tool services to divert/block prompts, enforce permissions, audit execution
- **ECA-driven reactions**: Use ECAs on Content entities for session state changes (compaction triggers, notifications)
- Custom tool registration API via addon mechanism
- Context transformation hooks (before/after tool calls)

### Phase 5: Integration & Polish (Week 9-10)
Complete integration with existing Moqui components and refine the user experience.

**Objectives:**
- Security context propagation to tools
- OpenSearch vectorization of content entities
- Performance optimization for high-volume tool calls
- Documentation and examples

## Key Technical Decisions

### 1. GroovyShell Execution Context

Unlike Moqui's existing GroovyShell service which provides broad access, `moqui-pi` will provide a **constrained execution context** where:

- Objects are wrapped to provide controlled access to services, entities, and screens
- Security is explicitly enforced at the object level
- The shell context includes only tools that have been populated into it
- Direct service calls require explicit permission grants

### 2. Service Entry Point Pattern

The primary entry point will be a Moqui service (e.g., `pi.prompt`) that:

1. Accepts a prompt text and optional parameters
2. Populates those parameters into the agent context
3. Executes Pi-Mono style tool calling loop
4. Returns structured results with event history

This allows both synchronous invocation from existing services and asynchronous processing for long-running tasks.

### 3. Tool Definition Model

Tools will be defined as Moqui resources (XML or JSON) that specify:
- Name, description, and parameters (TypeBox-like schema in Groovy)
- Execution handler (Groovy script or service reference)
- Optional custom rendering configuration for TUI output

This enables tools to be versioned alongside the rest of the Moqui application.

**Tool Interception via SECA**: Pi-Mono's `tool_call` event interception maps naturally to Moqui SECAs. A SECA registered on a tool service can:
- Block execution (return error)
- Modify parameters before execution
- Add audit/logging hooks
- Enforce permission gates

### 4. Session Storage

Session state will be stored using Moqui's Content entity system:
- Each session is a content item
- Messages are stored as child content items or as JSON fields
- Supports branching and forking via Moqui's existing versioning patterns
- Enables persistence across server restarts without external dependencies

## Dependencies & Integrations

### Required OpenSearch Integration
- Vector search capability must be available in the target OpenSearch instance
- Content entities should have vector embeddings computed on create/update
- Search tool will leverage this for semantic queries across documents and entities

### Moqui Security Integration
- Tools execute within a security context that can be elevated as needed
- Users can grant temporary permissions to specific tools (e.g., "allow file write")
- Security constraints are enforced at the GroovyShell level

## Success Criteria

1. **Functionality**: Agent can read/write files, search content, invoke services, and perform entity operations
2. **Performance**: Tool execution latency < 50ms for simple operations (excluding I/O)
3. **Extensibility**: New tools can be added via addon without code changes to core
4. **Reliability**: Session state survives server restarts
5. **Integration**: Works seamlessly with existing Moqui services and screens
