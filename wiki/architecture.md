# Moqui Pi Architecture Overview

## System Diagram

```mermaid
flowchart TB
    subgraph "Pi-Mono Agent"
        Tools[Tools] 
        Extensions[Extensions]
        Sessions[Sessions]
        Models[Models]
    end
    
    subgraph "Moqui Pi Layer"
        GroovyShell[GroovyShell Context<br/>(MoquiCtx)]
        SECA[SECA/ECA Interceptors]
        Entities[Moqui Entities<br/>PiSession, PiPrompt,<br/>PiSkill, PiConfig]
    end
    
    subgraph "Moqui Framework"
        Screens[Screens]
        Services[Services]
        EntityEngine[Entities]
        OpenSearch[OpenSearch]
    end
    
    Tools & Extensions & Sessions & Models --> GroovyShell
    GroovyShell <--> SECA
    SECA <--> Entities
    GroovyShell --> Screens & Services & EntityEngine & OpenSearch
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

```mermaid
sequenceDiagram
    participant A as Agent
    participant G as GroovyShell
    participant S as SECA Interceptor
    participant M as Moqui Framework
    participant E as ECA Trigger
    
    A->>G: moqui_screen_action(path, params)
    activate G
    G->>S: Check permissions (user role + artifact)
    activate S
    S-->>G: Permission granted/denied
    deactivate S
    alt permission denied
        G-->>A: Return error
    else permission granted
        G->>M: Execute screen action
        activate M
        M-->>G: Screen result (MARIA/compact)
        deactivate M
        G->>E: Log to audit table
        activate E
        E-->>G: Audit ID
        deactivate E
        G-->>A: Response with result
    end
    deactivate G
```

### Compaction Trigger Flow

```mermaid
flowchart LR
    Insert[Agent Tool Call] --> CreateEntry[Create PiSessionEntry]
    CreateEntry --> Trigger[ECA Insert Trigger Fires]
    Trigger --> Count{Count > Threshold?}
    Count -- No --> End([No Action])
    Count -- Yes (>50) --> CheckTime{Minutes Since<br/>Last Compaction?}
    CheckTime -- < 30 min --> End
    CheckTime -- > 30 min --> Compact[CompactSession Service]
    Compact --> Summarize[Summarize Messages]
    Summarize --> AddEntry[Add Summary Entry]
    AddEntry --> Log[Audit Log Entry]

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
