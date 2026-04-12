# Mermaid Diagrams in Moqui Pi Wiki

This document explains how to create and use Mermaid.js diagrams throughout the Moqui Pi wiki.

## Quick Reference

```mermaid
graph LR
    A[Agent] --> B[GroovyShell Context]
    B --> C[Moqui Framework]
    C --> D[Screen/Service/Entity]
    D --> E[Result to Agent]
```

---

## Diagram Types

### Flowcharts (Sequence of Operations)

Use flowcharts to show execution order and decision points.

```mermaid
flowchart TD
    Start([Agent Tool Call]) --> Context[GroovyShell MoquiContext]
    Context --> Check{Permission Check}
    Check -- Denied --> Error[Return Error]
    Check -- Allowed --> Execute[Execute Screen/Service]
    Execute --> Audit[ECA: Log Action]
    Audit --> Result([Return to Agent])
```

### Sequence Diagrams (Time-Based Interactions)

Use sequence diagrams to show interactions between components over time.

```mermaid
sequenceDiagram
    participant A as Agent
    participant G as GroovyShell
    participant S as SECA
    participant M as Moqui Framework
    participant E as ECA
    
    A->>G: moqui_screen_action(path, params)
    G->>S: Check permissions
    S-->>G: Permission granted
    G->>M: Execute screen
    M-->>G: Screen result
    G->>E: Log execution
    E-->>A: Response with audit ID
```

### Class Diagrams (Entity Models)

Use class diagrams to show entity relationships and attributes.

```mermaid
classDiagram
    class PiSession {
        +String sessionId
        +String userId
        +String model
        +Map config
    }
    
    class PiSessionEntry {
        +String entryId
        +String sessionId
        +String role
        +String content
        +Timestamp timestamp
    }
    
    PiSession "1" --> "*" PiSessionEntry : contains
```

### State Diagrams (State Transitions)

Use state diagrams to show lifecycle states.

```mermaid
stateDiagram-v2
    [*] --> Pending
    Pending --> Processing: Tool Call Received
    Processing --> Success: Execution Complete
    Processing --> Failed: Exception Thrown
    Success --> [*]
    Failed --> [*]
```

### Entity Relationship Diagrams (ERD)

Use ERDs for database schema visualization.

```mermaid
erDiagram
    PI_SESSION ||--o{ PI_SESSION_ENTRY : contains
    PI_SESSION {
        string session_id PK
        string user_id FK
        string model
        timestamp created_stamp
    }
    PI_SESSION_ENTRY {
        string entry_id PK
        string session_id FK
        string parent_id
        string role
        text content
    }
```

---

## Common Patterns

### Agent-Moqui Integration Pattern

```mermaid
graph TB
    subgraph Pi-Mono
        Agent[AI Agent] --> Tools[Tool Registry]
        Tools --> MCP[MCP Protocol]
    end
    
    subgraph Moqui-Pi Extension
        MCP --> Handler[Request Handler]
        Handler --> Context[MoquiContext]
    end
    
    subgraph Moqui Framework
        Context --> Screens[Screen Framework]
        Context --> Services[Service Engine]
        Context --> Entities[Entity Engine]
        
        SECA[SECA Interceptors] -.-> Screens
        SECA -.-> Services
        
        ECA[ECA Triggers] -.-> Entities
    end
```

### Compaction Trigger Flow

```mermaid
flowchart LR
    Insert[Insert PiSessionEntry] --> Count{Count > Threshold?}
    Count -- No --> End([No Action])
    Count -- Yes --> CheckTime{Minutes Since Last?}
    CheckTime -- < 30 min --> End
    CheckTime -- > 30 min --> Compact[Compact Session]
    Compact --> Log[Audit Log Entry]
```

---

## Tips for Wiki Authors

1. **Keep diagrams focused**: One diagram per concept or flow
2. **Use consistent styling**: Stick to one diagram type for similar concepts
3. **Label clearly**: Use descriptive node labels that explain the component's role
4. **Direction matters**: Use `TD` (top-down) for processes, `LR` (left-right) for data flows
5. **Subgraphs for grouping**: Use subgraph blocks to show logical boundaries (e.g., Pi-Mono vs Moqui)

---

## Example: Full Architecture Overview

```mermaid
flowchart TB
    subgraph "Pi-Mono Agent"
        A[Model] --> B[Session Manager]
        B --> C[Tool Executor]
    end
    
    subgraph "Moqui-Pi Layer"
        C --> D[GroovyShell Context]
        D --> E[SECA Interceptors]
        E --> F[ECA Triggers]
    end
    
    subgraph "Moqui Framework"
        F --> G[Screens]
        F --> H[Services]
        F --> I[Entities]
        F --> J[OpenSearch]
    end
    
    G & H & I & J --> K[Response to Agent]
```

---

*See also: [architecture.md](./architecture.md), [ecas-seca-patterns.md](./ecas-seca-patterns.md)*
