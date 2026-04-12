# GroovyShell Context API Reference

## Overview

```mermaid
classDiagram
    class MoquiContext {
        +screen(path, renderMode, params)
        +service(group, name, params)
        +entity(entityName, operation, fields)
    }
    
    class ScreenResult {
        +String summary
        +List~Form~ forms
        +List~Grid~ grids
        +Map actions
    }
    
    class ServiceResult {
        +boolean success
        +Map result
        +List~String~ errors
    }
    
    class EntityResult {
        +data
        +boolean success
    }
    
    MoquiContext --> ScreenResult : returns
    MoquiContext --> ServiceResult : returns
    MoquiContext --> EntityResult : returns

## Instantiation

```groovy
// Created by Moqui Pi service and injected into agent session
def moquiCtx = new MoquiContext(delegate: dispatcher, user: delegatingUser)
```

## Core Methods

### screen() - Screen Execution

Execute a screen and return structured output (MARIA or compact mode).

**Signature:**
```groovy
ScreenResult screen(String path, String renderMode = "compact", Map parameters = [:])
```

**Parameters:**
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `path` | String | Yes | Screen path (e.g., `/PopCommerce/Catalog/Product/FindProduct`) |
| `renderMode` | String | No | Output format: `"aria"`, `"compact"`, `"mcp"`, `"text"`, `"html"` (default: `"compact"`) |
| `parameters` | Map | No | Form parameters or action parameters |

**Returns:**
```groovy
[
  summary: String,           // Human-readable screen summary
  forms: List<Form>,         // Available forms on screen
  grids: List<Grid>,         // Data tables with column info
  actions: Map<String, ActionInfo>  // Executable actions
]
```

**Example:**
```groovy
def result = moquiCtx.screen("/Catalog/Product/FindProduct", "compact")
println result.summary  // "20 products. Forms: NewProductForm..."
```

---

### service() - Service Invocation

Invoke a Moqui service with parameters, executing in the agent's security context.

**Signature:**
```groovy
ServiceResult service(String group, String name, Map parameters = [:])
ServiceResult service(String fullName, Map parameters = [:])  // e.g., "mantle.product#findProduct"
```

**Parameters:**
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `group` / `fullName` | String | Yes | Service group:name or full service name |
| `parameters` | Map | No | Input parameters for the service |

**Returns:**
```groovy
[
  success: boolean,          // Whether service executed successfully
  result: Map,               // Service output fields (if successful)
  errors: List<String>,      // Error messages (if failed)
]
```

**Example:**
```groovy
def result = moquiCtx.service("mantle.product", "createProduct", [
  productId: "PROD-001",
  productName: "Widget Pro"
])
println result.success  // true
println result.productId  // "PROD-001"
```

---

### entity() - Entity Operations

Perform CRUD operations on Moqui entities with user security context.

**Signature:**
```groovy
EntityResult entity(String entityName, String operation, Map fields = [:])
```

**Operations:** `findList`, `findOne`, "create", "update", "delete"

**Parameters:**
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `entityName` | String | Yes | Entity name (e.g., `"mantle.product.Product"`) |
| `operation` | String | Yes | CRUD operation type |
| `fields` | Map | No | Field conditions or values to set |

**Returns:**
```groovy
[
  data: List<Map> or Map,    // Entity records or single record
  success: boolean,          // Operation status
]
```

**Example:**
```groovy
// Find products by name pattern
def products = moquiCtx.entity("mantle.product.Product", "findList", [
  productName: "_Widget_"
])

// Create a new product
def created = moquiCtx.entity("mantle.product.Product", "create", [
  productId: "PROD-NEW",
  productName: "New Widget"
])
```

---

## Security Context Inheritance

```mermaid
sequenceDiagram
    participant A as Agent (as User X)
    participant G as MoquiContext
    participant SM as Security Manager
    participant M as Moqui Framework
    
    A->>G: screen(path, renderMode)
    activate G
    G->>SM: Check user role & permissions
    activate SM
    SM-->>G: Permission granted (as User X)
    deactivate SM
    G->>M: Execute with User X context
    activate M
    M-->>G: Screen result
    deactivate M
    G-->>A: Result
    deactivate G

**Example Scenario:**
If agent executes as user `john.doe` with `READ_ONLY` role:
- Can call `screen(path, "compact")` to browse
- Cannot execute actions requiring write permission (SECA blocks)
- `entity("...", "create", ...)` returns error due to insufficient permissions

---

## Error Handling

All methods throw checked exceptions that can be caught and handled:

```groovy
try {
  def result = moquiCtx.screen("/Invalid/Path", "compact")
} catch (ScreenNotFoundException e) {
  println "Screen not accessible: ${e.message}"
} catch (PermissionDeniedException e) {
  println "Insufficient permissions for this screen"
}
```

**Common Exceptions:**
| Exception | Cause |
|-----------|-------|
| `ScreenNotFoundException` | Screen path doesn't exist or user lacks permission |
| `PermissionDeniedException` | User role doesn't allow operation |
| `ServiceExecutionException` | Service failed to execute (validation error, business rule violation) |
| `EntityAccessException` | Entity operation denied by security context |

---

## Usage in Pi Extension

```mermaid
graph LR
    subgraph "Pi-Mono"
        Agent[AI Agent] --> ToolRegistry[Tool Registry]
    end
    
    subgraph "Moqui-Pi Extension"
        ToolRegistry --> Handler[Extension Handler]
        Handler --> GroovyShell[GroovyShell Context]
    end
    
    subgraph "Moqui Framework"
        GroovyShell --> Screens[Screens]
        GroovyShell --> Services[Services]
        GroovyShell --> Entities[Entities]
    end

```typescript
// In moqui-pi-extension.ts
pi.registerTool({
  name: "moqui_screen_browse",
  description: "Browse a Moqui screen and return structured output",
  parameters: Type.Object({
    path: Type.String(),
    renderMode: Type.Optional(Type.Enum(["aria", "compact", "mcp"])),
    parameters: Type.Optional(Type.Object({})),
  }),
  async execute(_toolCallId, params) {
    // Delegate to MoquiContext.screen() via GroovyShell
    const result = await moquiService.executeScreen(params);
    return { content: [{ type: "text", text: JSON.stringify(result) }] };
  }
});
```

---

*See also: [architecture.md](./architecture.md), [security-model.md](./security-model.md)*
