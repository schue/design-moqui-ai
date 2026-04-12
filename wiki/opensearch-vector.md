# OpenSearch Vector Integration Guide

```mermaid
flowchart LR
    subgraph "Content Sources"
        Prompts[PiPrompt Templates]
        Skills[PiSkill Context]
        Screens[Screen Narratives]
    end
    
    subgraph "Embedding Generation"
        TextToVector[Text → Vector Embedding]
        Model[Embeddings Model<br/>text-embedding-3-small]
    end
    
    subgraph "OpenSearch Indices"
        PromptIndex[moqui-pi-prompts]
        SkillIndex[moqui-pi-skills]
        ScreenIndex[moqui-pi-screens]
    end
    
    Prompts --> TextToVector
    Skills --> TextToVector
    Screens --> TextToVector
    TextToVector --> Model
    Model --> PromptIndex & SkillIndex & ScreenIndex

---

## Configuration

### 1. Enable Vector Search in MoquiConf.xml

```xml
<!-- In MoquiConf.xml -->
<moqui-conf>
  <!-- OpenSearch connection settings -->
  <setting name="opensearch.host">localhost</setting>
  <setting name="opensearch.port">9200</setting>
  
  <!-- Vector search configuration for Pi -->
  <setting name="pi.vector.enabled">true</setting>
  <setting name="pi.vector.indexPrefix">moqui-pi-</setting>
  <setting name="pi.vector.embeddingsModel">text-embedding-3-small</setting>
  <setting name="pi.vector.dimensions">1536</setting>
  
  <!-- Similarity search settings -->
  <setting name="pi.vector.similarityMetric">cosine</setting>
  <setting name="pi.vector.maxResults">10</setting>
  <setting name="pi.vector.minScore">0.3</setting>
</moqui-conf>
```

### 2. Index Configuration

Separate indices are created for different content types:

| Content Type | Index Name | Description |
|--------------|------------|-------------|
| Prompts | `moqui-pi-prompts` | PiPrompt templates with embeddings |
| Skills | `moqui-pi-skills` | PiSkill context text embeddings |
| Screens | `moqui-pi-screens` | Screen narratives and descriptions |

---

## Embedding Generation

### 1. Prompt Embeddings

When a prompt is created or updated, its template text is embedded:

```groovy
def generatePromptEmbedding(PiPrompt prompt) {
  def embedding = embeddingService.create([
    text: prompt.templateText + " " + (prompt.description ?: ""),
    model: CONFIG.pi.vector.embeddingsModel
  ])
  
  opensearch.index([
    index: "${CONFIG.pi.vector.indexPrefix}prompts",
    id: prompt.contentId,
    body: [
      content_id: prompt.contentId,
      prompt_name: prompt.promptName,
      template_text: prompt.templateText,
      embedding: embedding.vector,  // Array of floats
      created_date: prompt.createdDate,
      version_number: prompt.versionNumber
    ]
  ])
}
```

### 2. Skill Embeddings

Skills are embedded similarly for semantic search:

```groovy
def generateSkillEmbedding(PiSkill skill) {
  def embedding = embeddingService.create([
    text: skill.contextText,
    model: CONFIG.pi.vector.embeddingsModel
  ])
  
  opensearch.index([
    index: "${CONFIG.pi.vector.indexPrefix}skills",
    id: skill.contentId,
    body: [
      content_id: skill.contentId,
      skill_name: skill.skillName,
      context_text: skill.contextText,
      domain_area: skill.domainArea ?: "general",
      embedding: embedding.vector,
      created_date: skill.createdDate
    ]
  ])
}
```

---

```mermaid
sequenceDiagram
    participant U as User
    participant A as Agent
    participant T as moqui_search_similar Tool
    participant O as OpenSearch
    
    U->>A: "I need to order some widgets"
    activate A
    A->>T: search_similar(query="order products")
    activate T
    T->>O: KNN query with embedding
    activate O
    Note over O: Cosine similarity<br/>search in prompt index
    O-->>T: Results (prompt list + scores)
    deactivate O
    T-->>A: Top matches returned
    deactivate T
    A->>U: Execute create_product_order prompt
    deactivate A

The `moqui_search_similar` tool enables agents to find relevant content:

```typescript
import { Type } from "@sinclair/typebox";

pi.registerTool({
  name: "moqui_search_similar",
  label: "Moqui Similarity Search",
  description: "Find prompts or skills similar to a query using semantic search",
  promptSnippet: "Search for relevant prompts and skills by meaning, not just keywords",
  parameters: Type.Object({
    query: Type.String({ 
      description: "Natural language query describing what you're looking for" 
    }),
    contentType: Type.Optional(Type.Enum(["prompt", "skill", "screen"])),
    limit: Type.Optional(Type.Integer({ default: 5, minimum: 1, maximum: 20 })),
    minScore: Type.Optional(Type.Number({ default: 0.3 }))
  }),
  async execute(_toolCallId, params) {
    const results = await moquiService.searchSimilar(params);
    return { 
      content: [{ type: "text", text: JSON.stringify(results) }] 
    };
  }
});
```

### Search Results Format

```json
{
  "query": "how to create a new product order",
  "contentType": "prompt",
  "results": [
    {
      "contentId": "PROMPT-001",
      "name": "create_product_order",
      "description": "Create an order for a product...",
      "score": 0.87,
      "snippet": "Create an order for ${productName} with quantity..."
    },
    {
      "contentId": "PROMPT-042", 
      "name": "process_sales_order",
      "description": "Process a standard sales order...",
      "score": 0.72,
      "snippet": "Execute the createSalesOrder service..."
    }
  ],
  "totalResults": 2,
  "searchTimeMs": 45
}
```

---

## Use Cases

### 1. Dynamic Prompt Selection

Agent receives ambiguous request and searches for relevant prompts:

```
User: "I need to order some widgets"
Agent: moqui_search_similar(query="order products", contentType="prompt")
→ Returns: create_product_order (score: 0.89)
Agent: Executes prompt with parameters extracted from user message
```

### 2. Skill Context Retrieval

Before executing a task, agent finds relevant skills:

```
User: "Check if we have enough inventory for this order"
Agent: moqui_search_similar(query="inventory stock check", contentType="skill")
→ Returns: inventory_management skill (score: 0.91)
Agent: Loads skill context and proceeds with execution
```

### 3. Screen Discovery

Agent needs to find the right screen for a task:

```
User: "Show me all orders from last week"
Agent: moqui_search_similar(query="view list of recent orders", contentType="screen")
→ Returns: /Sales/Order/FindOrder (score: 0.85)
Agent: moqui_screen_browse(path="/Sales/Order/FindOrder")
```

---

```mermaid
flowchart LR
    subgraph "Content Change"
        Create[Create/Update Content]
    end
    
    subgraph "ECA Trigger"
        InsertTrigger[Insert Trigger Fires]
        UpdateTrigger[Update Trigger Fires]
    end
    
    subgraph "Embedding Service"
        Generate[Generate Embedding]
        IndexDoc[Index in OpenSearch]
    end
    
    Create --> InsertTrigger & UpdateTrigger
    InsertTrigger --> Generate
    UpdateTrigger --> Generate
    Generate --> IndexDoc

```xml
<!-- service/definition/PiEcAs.xml -->
<eca name="contentEmbeddingTrigger">
  <description>Generate embeddings when prompts/skills change</description>
  
  <!-- On prompt insert -->
  <trigger type="insert" entity="PiPrompt">
    <condition>true()</condition>
    
    <action>
      // Generate and store embedding in OpenSearch
      opensearchVectorService.indexPrompt(record)
    </action>
  </trigger>
  
  <!-- On prompt update -->
  <trigger type="update" entity="PiPrompt">
    <condition>true()</condition>
    
    <action>
      // Re-index with updated content
      opensearchVectorService.updatePromptEmbedding(record)
    </action>
  </trigger>
  
  <!-- On skill insert/update -->
  <trigger type="insert" entity="PiSkill">
    <condition>true()</condition>
    
    <action>
      opensearchVectorService.indexSkill(record)
    </action>
  </trigger>
</eca>
```

---

## Performance Considerations

### Latency Targets

| Operation | Target Latency | Notes |
|-----------|---------------|-------|
| Embedding generation | < 200ms | Per document |
| Similarity search | < 100ms | For default limit of 5 results |
| Index update (ECA) | Async, non-blocking | Does not block content save |

### Token Cost Optimization

- Use smaller embedding model for high-volume searches (`text-embedding-3-small`)
- Reserve larger models (`text-embedding-3-large`) for critical prompts requiring precision

---

## Troubleshooting

### Common Issues

| Issue | Diagnosis | Resolution |
|-------|-----------|------------|
| Low similarity scores | Check embedding model match | Ensure same model used for generation and search |
| Slow searches | Review index size | Add more documents or use filtering |
| Missing content in results | Verify ECA trigger firing | Check audit log for indexing events |

### Monitoring Queries

```sql
-- Recent indexing operations
SELECT * FROM AgentActionLog 
WHERE actionType = 'embedding_index' 
ORDER BY logDate DESC LIMIT 10;

-- Search performance
SELECT AVG(executionTimeMs) as avgSearchTime 
FROM AgentActionLog 
WHERE actionType = 'similarity_search';
```

---

*See also: [architecture.md](./architecture.md), [content-prompt-skill.md](./content-prompt-skill.md)*
