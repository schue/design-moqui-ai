# Moqui Pi Architecture Overview

## System Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                        PI-MONO AGENT                               │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐           │
│  │   Tools  │  │ Extensions│  │ Sessions │  │ Models   │           │
│  └─────┬────┘  └─────┬────┘  └─────┬────┘  └─────┬────┘           │
└────────┼─────────────┼──────────────┼─────────────┼────────────────┘
         │             │              │             │
         ▼             ▼              ▼             ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     MOQUI PI COMPONENT                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────────┐ │
│  │ GroovyShell  │  │ SECA/ECA     │  │ Moqui Entities           │ │
│  │ Context      │◄─┤ Interceptors │  │ PiSession, PiPrompt,     │ │
│  │ (MoquiCtx)   │  │              │  │ PiSkill, PiConfig        │ │
│  └──────┬───────┘  └──────────────┘  └──────────────────────────┘ │
│         │                                                          │
│         ▼                                                          │
│  ┌────────────────────────────────────────────────────────────┐   │
│  │                    MOQUI FRAMEWORK                         │   │
│  │  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌──────────────┐  │   │
│  │  │ Screens │  │ Services│  │ Entities│  │ OpenSearch   │  │   │
│  │  └─────────┘  └─────────┘  └─────────┘  └──────────────┘  │   │
│  └────────────────────────────────────────────────────────────┘   │
└────────────────────────────────────────────────────────────────────┘
```

## Core Components

### 1. GroovyShell Context (`MoquiContext`)

The `MoquiContext` object is injected into the GroovyShell execution environment, providing a constrained API for agents to interact with Moqui:

| Method | Description | Security Enforcement |
|--------|-------------|---------------------|
| `screen(path, renderMode)` | Execute screen and return structured output | User role → artifact permission on screen path |
| `service(group, name, params)` | Invoke service with parameters | Service artifact authorization + user context |
| `entity(entityName, operation, fields)` | CRUD operations on entities | Entity-level permissions + field access control |

### 2. SECA Interceptors

Service Component Authorization interceptors provide permission gates and audit logging:

- **Before Trigger**: Permission check before tool execution
- **After Trigger**: Audit log entry after successful execution
- **Exception Trigger**: Error handling for failed operations

```groovy
// Example SECA definition
<seca name="agentToolPermission" service="mcp#executeScreenAction">
  <trigger type="before">
    <condition>user.hasRole('AGENT')</condition>
    <action>checkArtifactPermission(screenPath, user.role)</action>
  </trigger>
</seca>
```

### 3. ECA Triggers

Entity Component Authorization triggers react to content changes:

- **Content Insert**: Track new session entries for compaction threshold
- **Content Update**: Notify on state changes (e.g., prompt execution result)
- **Content Delete**: Cleanup related data when sessions are archived

```groovy
// Example ECA definition
<eca name="sessionCompactionTrigger" entity="PiSessionEntry">
  <trigger type="insert">
    <condition>countEntries(sessionId) > CONFIG.compactionThreshold</condition>
    <action>compactSession(sessionId)</action>
  </trigger>
</eca>
```

### 4. Entity Model

Core entities for Moqui Pi:

| Entity | Purpose | Key Fields |
|--------|---------|------------|
| `PiSession` | Session metadata and configuration | sessionId, userId, model, config |
| `PiSessionEntry` | Individual messages/tool calls in session tree | entryId, parentId, type, content |
| `PiPrompt` | Prompt templates (extends Content) | name, template, parameters |
| `PiSkill` | Skill definitions (extends Content) | name, description, context |
| `PiConfig` | Runtime configuration | key, value, scope |

## Data Flow

### Screen Action Execution

```
1. Agent calls tool: moqui_screen_action(path="/Catalog/Product/Create", params={...})
2. GroovyShell receives call via MoquiContext.screen() method
3. SECA interceptor checks user role and artifact permission
4. Screen framework executes action with user's security context
5. Result rendered in MARIA/compact mode
6. ECA trigger logs execution to audit table
7. Response returned to agent
```

### Compaction Trigger Flow

```
1. Agent makes tool call → PiSessionEntry inserted
2. ECA insert trigger fires
3. Count entries for session exceeds threshold (e.g., 50)
4. CompactSession service invoked
5. Messages summarized, early entries marked as compacted
6. New summary entry added to session tree
```

## Security Model

### Role-Based Access Control

Agents execute with the security context of their assigned user:

| User Role | Screen Access | Service Access | Entity Access |
|-----------|---------------|----------------|---------------|
| `AGENT_READ_ONLY` | Browse screens only | Read services only | SELECT on entities |
| `AGENT_FULL` | Browse + execute | All services | CRUD on entities |
| `ADMIN_AGENT` | Full access with admin privileges | Admin services enabled | All operations including system tables |

### Artifact Authorization

Moqui's artifact authorization is enforced at multiple levels:

1. **Screen Level**: Agent can only navigate to screens their user role permits
2. **Service Level**: Services execute with caller's permission context
3. **Entity Level**: Field access control applies (e.g., read-only fields)

## Integration Points

### With Moqui Framework

- **Screen Framework**: Used for agent interaction surface via MARIA transform
- **Service Engine**: Executes business logic invoked by agents
- **Security Manager**: Provides user context and permission checks
- **Notification System**: Delivers ECA-triggered events to extensions

### With Pi-Mono SDK

- **Extension API**: TypeScript extension registers tools and handles events
- **SessionManager**: Maps to `PiSession` entity for persistence
- **ModelRegistry**: Configured via `PiConfig` entity + runtime settings

---

*See also: [security-model.md](./security-model.md), [groovyshell-context.md](./groovyshell-context.md)*
