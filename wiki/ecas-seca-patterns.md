# ECA and SECA Patterns for Moqui Pi

## Overview

Moqui Pi leverages Moqui's native Event Component Authorization (ECA) and Service Component Authorization (SECA) frameworks to implement permission gates, audit logging, and compaction triggers. This approach uses patterns Moqui developers already know rather than introducing new extension infrastructure.

---

## SECA Patterns

```mermaid
flowchart LR
    subgraph "SECA Interceptors"
        Before[Before Trigger] --> Check{Permission Check}
        Check -- Denied --> ThrowError[Throw Exception]
        Check -- Allowed --> Execute[Allow Execution]
        After[After Trigger] -.-> Audit[Audit Log]
        Exception[Exception Trigger] -.-> ErrorLog[Error Log]
    end
```

### 1. Permission Gate Pattern

Blocks tool execution based on user role and artifact authorization.

**Use Case:** Prevent read-only agents from executing write operations.

```xml
<!-- service/definition/PiSecas.xml -->
<seca name="agentToolPermissionGate">
  <description>Block unauthorized agent actions</description>
  
  <!-- Intercept before screen action execution -->
  <trigger type="before" service="mcp#executeScreenAction">
    <condition>user.hasRole('AGENT_')</condition>
    
    <action>
      // Check if user has write permission for this screen path
      def hasWritePermission = securityManager.hasAuthorization(
        user, 
        'screen:' + input.screenPath + ':write'
      )
      
      if (!hasWritePermission) {
        throw new moqui.exception.PermissionDeniedException(
          "User ${user.userId} cannot execute actions on screen ${input.screenPath}"
        )
      }
    </action>
  </trigger>
</seca>
```

### 2. Audit Logging Pattern

Captures all agent actions for observability and debugging.

**Use Case:** Track every tool call with parameters and results.

```xml
<seca name="agentActionAudit">
  <description>Audit log for all agent actions</description>
  
  <!-- After successful execution -->
  <trigger type="after" service="mcp#executeScreenAction">
    <condition>true()</condition>
    
    <action>
      // Log to AgentActionLog entity
      auditLogService.log([
        logDate: now(),
        userId: user.userId,
        sessionId: input.sessionId,
        actionType: 'screen_action',
        targetPath: input.screenPath,
        parametersJson: JSON.serialize(input.parameters),
        resultStatus: 'success',
        executionTimeMs: context.executionTime ?: 0
      ])
    </action>
  </trigger>
  
  <!-- On exception -->
  <trigger type="exception" service="mcp#executeScreenAction">
    <condition>true()</condition>
    
    <action>
      auditLogService.log([
        logDate: now(),
        userId: user.userId,
        sessionId: input.sessionId,
        actionType: 'screen_action',
        targetPath: input.screenPath,
        resultStatus: 'error',
        errorMessage: exception.message
      ])
    </action>
  </trigger>
</seca>
```

### 3. Rate Limiting Pattern

Restricts execution frequency for expensive operations.

**Use Case:** Prevent agents from making too many screen browse calls in short time.

```xml
<seca name="screenBrowseRateLimit">
  <description>Rate limit screen browsing</description>
  
  <trigger type="before" service="mcp#renderScreenNarrative">
    <condition>true()</condition>
    
    <action>
      def sessionId = input.sessionId
      def now = new Date()
      
      // Count requests in last minute for this session
      def recentRequests = auditLogService.countRecentActions(
        sessionId, 
        'screen_browse', 
        60 * 1000  // last 60 seconds
      )
      
      if (recentRequests > CONFIG.maxScreenBrowsesPerMinute) {
        throw new moqui.exception.RateLimitException(
          "Rate limit exceeded: max ${CONFIG.maxScreenBrowsesPerMinute} browses per minute"
        )
      }
    </action>
  </trigger>
</seca>
```

---

## ECA Patterns

```mermaid
flowchart LR
    subgraph "ECA Triggers"
        Insert[Insert Trigger] --> Process{Condition Check}
        Update[Update Trigger] --> Process
        Delete[Delete Trigger] --> Process
        Process -- True --> ExecuteAction[Execute Action]
        Process -- False --> Skip[Skip]
        ExecuteAction -.-> Notify[Publish Event]
    end
```

### 1. Compaction Trigger Pattern

Automatically triggers session compaction when entry count exceeds threshold.

**Use Case:** Prevent unbounded conversation growth.

```xml
<!-- service/definition/PiEcAs.xml -->
<eca name="sessionCompactionTrigger">
  <description>Auto-compact sessions exceeding threshold</description>
  
  <!-- Trigger on new session entry insertion -->
  <trigger type="insert" entity="PiSessionEntry">
    <condition>true()</condition>
    
    <action>
      def sessionId = record.sessionId
      
      // Count total entries for this session
      def entryCount = piSessionEntryService.countEntries(sessionId)
      
      if (entryCount > CONFIG.compactionThreshold ?: 50) {
        // Check if already compacted recently to avoid over-compacting
        def lastCompaction = auditLogService.getLastAction(
          sessionId, 
          'compaction'
        )
        
        def now = new Date()
        def minutesSinceLast = (now.getTime() - lastCompaction?.logDate?.getTime()) / 60000
        
        if (!lastCompaction || minutesSinceLast > CONFIG.minMinutesBetweenCompactions ?: 30) {
          piSessionService.compactSession(sessionId, [
            customInstructions: "Summarize conversation up to entry ${entryCount}"
          ])
          
          auditLogService.log([
            logDate: now(),
            sessionId: sessionId,
            actionType: 'compaction',
            resultStatus: 'triggered'
          ])
        }
      }
    </action>
  </trigger>
</eca>
```

### 2. Session State Notification Pattern

Notifies extensions when session state changes significantly.

**Use Case:** Enable external systems to react to agent activities.

```xml
<eca name="sessionStateNotification">
  <description>Notify on significant session events</description>
  
  <!-- New user message -->
  <trigger type="insert" entity="PiSessionEntry">
    <condition>record.role == 'user'</condition>
    
    <action>
      dispatcher.getEventPublisher().publish('pi.session.userMessage', [
        sessionId: record.sessionId,
        entryId: record.entryId,
        content: record.content,
        timestamp: record.timestamp
      ])
    </action>
  </trigger>
  
  <!-- Tool result received -->
  <trigger type="insert" entity="PiSessionEntry">
    <condition>record.role == 'toolResult'</condition>
    
    <action>
      dispatcher.getEventPublisher().publish('pi.session.toolResult', [
        sessionId: record.sessionId,
        entryId: record.entryId,
        toolName: record.toolName ?: 'unknown',
        timestamp: record.timestamp
      ])
    </action>
  </trigger>
</eca>
```

### 3. Content Cleanup Pattern

Cascading cleanup when sessions are archived or deleted.

**Use Case:** Prevent orphaned data and maintain database health.

```xml
<eca name="sessionCleanup">
  <description>Cleanup related data on session deletion</description>
  
  <trigger type="delete" entity="PiSession">
    <condition>true()</condition>
    
    <action>
      def sessionId = record.sessionId
      
      // Delete all session entries (cascade via foreign key, but also log)
      def entryCount = piSessionEntryService.countEntries(sessionId)
      
      auditLogService.log([
        logDate: now(),
        sessionId: sessionId,
        actionType: 'cleanup',
        resultStatus: 'completed',
        entriesDeleted: entryCount
      ])
    </action>
  </trigger>
</eca>
```

---

## Configuration Values

SECA/ECA behavior is configurable via `PiConfig`:

| Key | Default | Description |
|-----|---------|-------------|
| `compactionThreshold` | 50 | Entry count before auto-compaction triggers |
| `minMinutesBetweenCompactions` | 30 | Minimum minutes between compaction operations |
| `maxScreenBrowsesPerMinute` | 60 | Rate limit for screen browsing per session |
| `auditLogLevel` | INFO | Verbosity of audit logging (DEBUG/INFO/WARN/ERROR) |

---

## Testing SECA/ECA Patterns

### Unit Test Example

```groovy
@Test
void "test permission gate blocks read-only agent"() {
  given:
  def user = mockUser('AGENT_READ_ONLY')
  
  when:
  moquiCtx.withUser(user).service("mcp#executeScreenAction", [
    screenPath: "/Catalog/Product/Create",
    action: "create",
    parameters: [productName: "Test"]
  ])
  
  then:
  def exception = thrown(moqui.exception.PermissionDeniedException)
  exception.message.contains("cannot execute actions")
}

@Test
void "test compaction triggers at threshold"() {
  given:
  def sessionId = 'test-session-123'
  def entries = (1..51).collect { 
    piSessionEntryService.create([sessionId: sessionId, role: 'user']) 
  }
  
  when:
  // Last insertion should trigger compaction
  def auditLog = auditLogService.getLastAction(sessionId, 'compaction')
  
  then:
  auditLog != null
  auditLog.resultStatus == 'triggered'
}
```

---

## Integration with Pi Extension

SECA/ECA patterns can be observed and extended via pi-mono extension events:

```typescript
// In moqui-pi-extension.ts

// Listen to compaction (via Moqui event published by ECA)
pi.on("session_compact", async (event, ctx) => {
  ctx.ui.notify(`Session compacted: ${event.compactedCount} entries summarized`, "info");
});

// Permission gates can also emit events for UI feedback
pi.on("tool_execution_start", async (event, _ctx) => {
  if (event.toolName === "moqui_screen_action") {
    // Could show loading indicator or permission check status
  }
});
```

---

*See also: [architecture.md](./architecture.md), [security-model.md](./security-model.md)*
