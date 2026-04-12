# PiPrompt and PiSkill Entity Definitions

## Overview

Moqui Pi stores prompts and skills as Moqui Content entities, leveraging existing content management features (versions, attachments, workflow) that Moqui developers already know.

```mermaid
classDiagram
    class Content {
        +String contentId PK
        +String name
        +String description
        +Timestamp createdDate
        +Timestamp lastUpdatedDate
        +int versionNumber
        +String statusId
    }
    
    class PiPrompt {
        +String promptName
        +LongText templateText
        +LongText parametersDefinition
    }
    
    class PiSkill {
        +String skillName
        +LongText contextText
        +String domainArea
    }
    
    Content <|-- PiPrompt : extends
    Content <|-- PiSkill : extends

Stores prompt templates with parameterized business logic written in plain English.

```xml
<!-- entity/definition/PiPrompts.xml -->
<entity-entity entity-name="PiPrompt" package-type="moqui-pi">
  <description>Prompt template for AI agent execution</description>
  
  <!-- Extends Content base table -->
  <extend entity-name="Content"/>
  
  <field name="promptName" type="String" length="255" require="true">
    <description>Unique prompt identifier/name</description>
  </field>
  <field name="templateText" type="LongText" require="true">
    <description>Prompt template with ${parameter} placeholders</description>
  </field>
  <field name="parametersDefinition" type="LongText">
    <description>JSON schema defining expected parameters</description>
  </field>
  <field name="description" type="String" length="510">
    <description>Human-readable description of prompt purpose</description>
  </field>
  
  <pk-field name="contentId"/>
  <foreign-entity entity-name="Content">
    <foreign-pk-field name="contentId"/>
  </foreign-entity>
</entity-entity>
```

**Example Prompt Data:**
```json
{
  "promptName": "create_product_order",
  "templateText": "Create an order for ${productName} with quantity ${quantity} for customer ${customerId}. Check inventory availability before creating the order.",
  "parametersDefinition": {
    "type": "object",
    "properties": {
      "productName": {"type": "string"},
      "quantity": {"type": "integer"},
      "customerId": {"type": "string"}
    },
    "required": ["productName", "quantity", "customerId"]
  }
}
```

---

### PiSkill Entity

Stores skill definitions that provide domain-specific context and instructions.

```xml
<!-- entity/definition/PiSkills.xml -->
<entity-entity entity-name="PiSkill" package-type="moqui-pi">
  <description>Skill definition for AI agent context</description>
  
  <!-- Extends Content base table -->
  <extend entity-name="Content"/>
  
  <field name="skillName" type="String" length="255" require="true">
    <description>Unique skill identifier/name</description>
  </field>
  <field name="contextText" type="LongText" require="true">
    <description>Skill context/instructions to inject into prompts</description>
  </field>
  <field name="domainArea" type="String" length="100">
    <description>Domain classification (e.g., 'inventory', 'orders', 'customers')</description>
  </field>
  
  <pk-field name="contentId"/>
  <foreign-entity entity-name="Content">
    <foreign-pk-field name="contentId"/>
  </foreign-entity>
</entity-entity>
```

**Example Skill Data:**
```json
{
  "skillName": "inventory_management",
  "domainArea": "inventory",
  "contextText": "You are an inventory management specialist. When processing orders, always check stock levels first. If quantity requested exceeds available stock, flag the order for review. Use the moqui_screen_browse tool to access /Inventory/FindProduct for real-time stock data."
}
```

---

## Content Inheritance Benefits

By extending Moqui's `Content` entity, prompts and skills inherit:

| Feature | Benefit |
|---------|---------|
| **Versioning** | Track changes to prompt/skill definitions over time |
| **Attachments** | Attach reference documents or examples |
| **Workflow** | Approval process before prompts go live |
| **Search/Filter** | Leverage existing content search capabilities |
| **Permissions** | Content-level security controls |

```mermaid
flowchart LR
    subgraph "Prompt + Skill Selection"
        UserRequest[User Request]
        LoadSkill[Load Relevant Skills]
        SelectPrompt[Select/Execute Prompt]
    end
    
    subgraph "Parameter Processing"
        ValidateParams{Validate Params}
        SubstituteVars[Substitute Variables]
    end
    
    subgraph "Execution"
        ExecuteEngine[Service Engine Execution]
        ReturnResult[Return Result]
    end
    
    UserRequest --> LoadSkill & SelectPrompt
    SelectPrompt --> ValidateParams
    ValidateParams -- Invalid --> Error[Error Response]
    ValidateParams -- Valid --> SubstituteVars
    SubstituteVars --> ExecuteEngine
    ExecuteEngine --> ReturnResult

```groovy
def executePrompt(String promptName, Map parameters) {
  // Find prompt by name (latest version)
  def prompt = piPromptService.findByName(promptName)
  
  // Validate parameters against schema
  if (!validateParameters(parameters, prompt.parametersDefinition)) {
    throw new ParameterValidationException("Invalid parameters")
  }
  
  // Substitute parameters into template
  String filledTemplate = substituteVariables(prompt.templateText, parameters)
  
  // Execute as service engine (similar to Moqui action execution)
  def result = dispatcher.getEngine().execute(filledTemplate)
  
  return result
}
```

### Skill Context Injection

Skills are injected into prompt context before execution:

```typescript
// In pi extension
pi.on("before_agent_start", async (event, ctx) => {
  // Load relevant skills based on domain or user request
  const skills = await loadRelevantSkills(event.prompt);
  
  return {
    message: {
      customType: "skill-context",
      content: skills.map(s => s.contextText).join("\n\n"),
      display: false,  // Don't show skill text to user directly
    }
  };
});
```

## Parameter Binding Rules

```mermaid
flowchart LR
    subgraph "Template with Variables"
        Template["Create order for ${productName}<br/>for customer ${user.userId}"]
    end
    
    subgraph "Parameter Resolution"
        DirectParams[Direct Params<br/>(from user input)]
        ContextVars[Context Vars<br/>(screen, user, etc.)]
        Functions[Built-in Functions<br/>(now(), date())]
    end
    
    subgraph "Filled Template"
        Result["Create order for Widget Pro<br/>for customer USER-123"]
    end
    
    Template --> DirectParams & ContextVars & Functions
    DirectParams & ContextVars & Functions --> Result

## Use Cases

### 1. Order Creation Prompt + Inventory Skill

**Prompt:** `create_product_order` with parameters `{productName, quantity, customerId}`

**Skill:** `inventory_management` provides stock-checking instructions

**Execution Result:**
```
Agent: "Checking inventory for Widget Pro... Current stock: 50 units. 
        Requested quantity (10) is available. Creating order..."
```

### 2. Customer Lookup Prompt + Support Skill

**Prompt:** `find_customer_by_email` with parameters `{email}`

**Skill:** `customer_support` provides support workflow context

**Execution Result:**
```
Agent: "Looking up customer with email john@example.com... 
        Found: John Smith (ID: CUST-001). Active since 2023. 
        Last order placed 5 days ago."
```

## Storage and Retrieval

### Create Prompt via Service

```groovy
def newPromptId = piPromptService.createPrompt([
  promptName: "new_prompt",
  templateText: "Do something with ${param}",
  parametersDefinition: '{"type":"object","properties":{"param":{"type":"string"}}}',
  description: "Example prompt"
])
```

### List Available Prompts

```groovy
def prompts = piPromptService.findAllPrompts([
  domainArea: "orders",
  statusId: "ContentActive"
])
```

### Update Prompt (Version Control)

```groovy
piPromptService.updatePrompt([
  contentId: promptId,
  templateText: newTemplate  // Creates new version
])
```

## Security Considerations

- **Read Access**: All prompts/skills readable by `AGENT_READ_ONLY` role
- **Create/Update**: Requires `CONTENT_MANAGE` permission (admin function)
- **Deletion**: Triggers ECA for cleanup of related execution history

---

*See also: [architecture.md](./architecture.md), [groovyshell-context.md](./groovyshell-context.md)*
