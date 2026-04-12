# Security Model for Moqui Pi Agents

## Overview

Moqui Pi enforces security boundaries through multiple layers, ensuring that AI agents operate within defined permissions while maintaining isolation from other users and system resources.

```mermaid
graph TB
    subgraph "Security Layer 1"
        AgentUser[Agent User Account] --> Roles[Role Assignment]
        Roles --> RO[AGENT_READ_ONLY]
        Roles --> AF[AGENT_FULL]
        Roles --> AA[ADMIN_AGENT]
    end
    
    subgraph "Security Layer 2"
        ArtifactAuth[Artifact Authorization]
        AuthScreen[Screen Permissions]
        AuthService[Service Permissions]
        AuthEntity[Entity Permissions]
        ArtifactAuth --> AuthScreen & AuthService & AuthEntity
    end
    
    subgraph "Security Layer 3"
        SECA[SECA Interceptors]
        BeforeTrigger[Before Trigger] -.-> PermissionGate[Permission Gate]
        AfterTrigger[After Trigger] -.-> AuditLog[Audit Log]
        ExceptionTrigger[Exception Trigger] -.-> ErrorLog[Error Log]
    end
    
    subgraph "Security Layer 4"
        GroovyShell[GroovyShell Context]
        Constrained[Constrained Access]
        Isolation[Execution Isolation]
    end
    
    AgentUser --> ArtifactAuth --> SECA --> GroovyShell

Every agent execution is associated with a Moqui user account with specific roles:

| Role | Description | Typical Use Case |
|------|-------------|------------------|
| `AGENT_READ_ONLY` | Browse screens, read entities only | Data analysis agents, reporting bots |
| `AGENT_FULL` | Full CRUD operations on assigned artifacts | Order processing, inventory management |
| `ADMIN_AGENT` | Administrative privileges including system tables | Configuration management, bulk updates |

**Configuration:**
```xml
<!-- In security.xml or user roles configuration -->
<user-role userId="AGENT_CLAUDE" roleId="AGENT_FULL"/>
<user-role userId="AGENT_ANALYSIS" roleId="AGENT_READ_ONLY"/>
```

### Layer 2: Artifact Authorization

Moqui's artifact authorization system controls access at fine granularity:

| Artifact Type | Permission Check | Enforcement Point |
|---------------|-----------------|-------------------|
| Screen | `screen.path` permission | Before screen render/action execution |
| Service | `service.group.name` permission | SECA interceptor before service call |
| Entity | `entity.name` + field permissions | GroovyShell entity() method |

**Example Permission Definition:**
```xml
<!-- In artifact-authorizations.xml -->
<artifact-authorization name="CATALOG_PRODUCT_READ">
  <description>Read access to product catalog screens</description>
  <resource-type>screen</resource-type>
  <resource-path>/PopCommerce/Catalog/Product/*</resource-path>
</artifact-authorization>

<security-group role-id="AGENT_READ_ONLY" authorization-id="CATALOG_PRODUCT_READ"/>
```

### Layer 3: SECA Interceptors (Permission Gates)

Service Component Authorization interceptors provide runtime permission checks:

**Before Trigger Pattern:**
```xml
<seca name="agentToolPermissionGate">
  <trigger type="before">
    <condition>user.hasRole('AGENT_')</condition>
    <action>
      <!-- Check artifact permission -->
      if (!securityManager.hasAuthorization(user, "CATALOG_PRODUCT_CREATE")) {
        throw new PermissionDeniedException("Cannot create products");
      }
    </action>
  </trigger>
</seca>
```

**After Trigger Pattern (Audit Logging):**
```xml
<seca name="agentActionAudit">
  <trigger type="after">
    <condition>true()</condition>
    <action>
      auditLogService.logAgentAction([
        userId: user.userId,
        actionType: service.name,
        parameters: params,
        timestamp: now()
      ])
    </action>
  </trigger>
</seca>
```

### Layer 4: GroovyShell Context Isolation

The `MoquiContext` object provides constrained access to prevent arbitrary code execution:

**Access Control:**
- **Allowed**: Screens, services, entities defined in configuration
- **Blocked**: Direct file system access, database connections outside entity layer
- **Restricted**: System-level operations require explicit permission elevation

## Security Context Flow

```mermaid
flowchart TB
    subgraph "Agent Request"
        ToolCall[Tool Call]
    end
    
    subgraph "SECA Before Interceptor"
        PermissionGate{Permission Check}
        GateFail[Reject] -.-> ErrorReturn[Error Response]
        GatePass[Allow]
    end
    
    subgraph "MoquiContext Execution"
        SecurityInherit[Security Context Inherited<br/>from User]
        ExecuteOp[Execute Operation]
    end
    
    subgraph "SECA After Interceptor"
        AuditLog[Audit Log Entry]
    end
    
    ToolCall --> PermissionGate
    PermissionGate -- Denied --> GateFail
    PermissionGate -- Allowed --> GatePass
    GatePass --> SecurityInherit --> ExecuteOp --> AuditLog

## Permission Matrix by Role

| Operation | AGENT_READ_ONLY | AGENT_FULL | ADMIN_AGENT |
|-----------|-----------------|------------|-------------|
| Browse screens | ✅ (read paths only) | ✅ | ✅ |
| Execute screen actions | ❌ | ✅ | ✅ |
| Read entities | ✅ | ✅ | ✅ |
| Create entities | ❌ | ✅ | ✅ |
| Update entities | ❌ | ✅ | ✅ |
| Delete entities | ❌ | ✅ | ✅ |
| Access system tables | ❌ | ❌ | ✅ |
| Configure models | ❌ | ❌ | ✅ |

## Audit Trail

All agent actions are logged with the following information:

```json
{
  "timestamp": "2026-04-12T10:30:00Z",
  "userId": "AGENT_CLAUDE",
  "sessionId": "sess_abc123",
  "actionType": "screen_action",
  "targetPath": "/Catalog/Product/Create",
  "parameters": {"productId": "PROD-NEW"},
  "resultStatus": "success",
  "executionTimeMs": 245,
  "tokenCost": 120
}
```

**Storage:** Audit entries stored in `AgentActionLog` entity (or custom audit table).

## Delegation Pattern

```mermaid
sequenceDiagram
    participant H as Human User
    participant A as Agent (Service Account)
    participant D as Delegatee Service
    participant M as MoquiContext
    
    H->>A: Request task execution
    activate A
    A->>D: getDelegatedUser(humanUserId)
    activate D
    D-->>A: Delegated User Context
    deactivate D
    A->>M: setDelegatingUser(delegatingUser)
    M-->>A: Context updated
    A->>M: service("mantle.order#createOrder", params)
    activate M
    Note over M: Executes as Human's<br/>permission level
    M-->>A: Result (as Human User)
    deactivate M
    A-->>H: Task completed

## Recommendations

1. **Start Conservative**: Begin agents with `AGENT_READ_ONLY` and expand permissions incrementally
2. **Audit Everything**: Enable audit logging from day one for observability
3. **Least Privilege Principle**: Grant minimum required artifact permissions per use case
4. **Separate Service Accounts**: Use dedicated user accounts for different agent types (e.g., `AGENT_PURCHASING`, `AGENT_INVENTORY`)

## Testing Security

To validate security enforcement:

```groovy
// Test 1: Verify read-only agent cannot create
def readOnlyCtx = moquiCtx.withUser("AGENT_READ_ONLY")
try {
  readOnlyCtx.service("mantle.product#createProduct", [...])
  fail "Should have thrown PermissionDeniedException"
} catch (PermissionDeniedException e) {
  pass "Correctly blocked creation"
}

// Test 2: Verify full agent can create
def fullCtx = moquiCtx.withUser("AGENT_FULL")
def result = fullCtx.service("mantle.product#createProduct", [...])
assert result.success == true
```

---

*See also: [architecture.md](./architecture.md), [groovyshell-context.md](./groovyshell-context.md)*
