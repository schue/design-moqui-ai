# Moqui Framework Reference

## Subproject: moqui-framework
**Path**: `/workspace/moqui-framework`
**Not modified** — reference only.

---

## Relevant Framework Capabilities

### Entity Facade
- CRUD, queries, view-entities, cache
- `extend-entity` for adding fields to framework entities from components
- Entity conditions, ordering, `disableAuthz()` for system-level operations

### Service Facade
- Sync/async service invocation: `ec.service.sync().name("...").parameters([:]).call()`
- Async: `ec.service.async().name("...").parameters([:]).call()`
- SECA (Service Event Condition Action) rules for post-service triggers
- Services defined in XML with inline Groovy `<script>` blocks
- `ServiceCallJob` for scheduled/ad-hoc jobs via `ServiceJob` entity

### Screen Facade
- Declarative XML screens, form-single/form-list, macro rendering
- `ScreenRenderImpl` for off-request rendering (used by MCP screen tools)

### Security
- `ArtifactAuthz` / `ArtifactGroup` / `ArtifactGroupMember` for authorization policy
- `ec.user.internalLoginUser(userId, false)` for identity switching
- Artifact types: `AT_SERVICE`, `AT_ENTITY`, `AT_REST_PATH`, `AT_SCREEN`
- Authz actions: `AUTHZA_CREATE`, `AUTHZA_VIEW`, `AUTHZA_UPDATE`, `AUTHZA_DELETE`, `AUTHZA_ALL`

### SystemMessage
- Built-in async message queue
- `SystemMessageType.consumeServiceName` routes messages to services
- Status flow: `SmsgReceived` → `SmsgConsumed` / `SmsgConfirmed` / `SmsgError`
- Used as the async backbone for LLM request/response lifecycle

### Wiki
- `WikiSpace`/`WikiPage` for document storage
- Used for prompt templates and documentation pages

### ToolFactory
- `org.moqui.context.ToolFactory<V>` — framework-level singleton lifecycle
- Registered in `MoquiDefaultConf.xml` `<tool-factory>` elements
- Used for: MCache, H2Server, SubEthaSMTP
- **Not used for tool registry** — too heavy, framework-level only

---

## Framework Entities Evaluated for Tool Registry

These were evaluated for reuse as the tool registry mechanism. See [moqui-ai-planning.md](moqui-ai-planning.md) for the decision.

### ArtifactGroup + ArtifactGroupMember
**Files**: `framework/entity/SecurityEntities.xml`
```
ArtifactGroup: artifactGroupId (PK), description
ArtifactGroupMember: artifactGroupId (PK), artifactName (PK), artifactTypeEnumId (PK), nameIsPattern, inheritAuthz, filterMap
ArtifactAuthz: artifactAuthzId (PK), userGroupId, artifactGroupId, authzTypeEnumId, authzActionEnumId
```
- **Purpose**: Groups services/entities for **authorization policy**
- **Dispatch**: `artifactName` is a service name when `artifactTypeEnumId=AT_SERVICE`
- **Why not for tool registry**: No LLM metadata (description, inputSchema). Designed for security policy, not tool metadata.
- **Still used**: For agent authorization (agent user group → artifact group → authz). Authorization is orthogonal to tool registration.

### ServiceJob + ServiceJobParameter
**File**: `framework/entity/ServiceEntities.xml`
```
ServiceJob: jobName (PK), description, serviceName, cronExpression, paused, topic, ...
ServiceJobParameter: jobName (PK), parameterName (PK), parameterValue
```
- **Purpose**: Named service dispatch on a schedule
- **Dispatch**: `serviceName` field, called by `ServiceCallJob`
- **Why not for tool registry**: About scheduling. No metadata fields for LLM tool definitions.

### SystemMessageType
**File**: `framework/entity/ServiceEntities.xml`
```
SystemMessageType: systemMessageTypeId (PK), description, consumeServiceName, sendServiceName, produceAckServiceName, ...
```
- **Purpose**: Routes messages to consume/send services
- **Dispatch**: `consumeServiceName` — called when a SystemMessage of this type is processed
- **Why not for tool registry**: Each type is one record (not a group). About message lifecycle, not tool enumeration.

### ServiceRegister
**File**: `framework/entity/ServiceEntities.xml`
```
ServiceRegister: serviceRegisterId (PK), serviceTypeEnumId, description, serviceName, configParameters
```
- **Purpose**: Unknown — completely unused in framework (defined but never referenced in code or data)
- **Why not for tool registry**: `configParameters` is `text-medium` (too short for JSON Schema). Generated PK, no enabled toggle, no grouping.

### Enumeration + EnumerationType + EnumGroupMember
**File**: `framework/entity/BasicEntities.xml`
```
EnumerationType: enumTypeId (PK), description
Enumeration: enumId (PK), enumTypeId, description, enumCode, parentEnumId, ...
EnumGroupMember: enumGroupEnumId (PK), enumId (PK), sequenceNum, memberInfo
```
- **Purpose**: General-purpose categorization and grouping
- **Used for**: `AiToolProvider` type (replaces proposed `AiToolProvider` entity). Tool providers are just enums.
- **Why not alone**: No fields for service dispatch, description, or schema.

---

## Framework Types Extended by moqui-ai

- `moqui.service.message.SystemMessage` — extended with LLM/agent fields (requestedByPartyId, effectiveUserId, productStoreId, aiConfigId, callbackServiceName, etc.)
- `moqui.basic.Enumeration` — AI service type enums, tool provider enums

## Framework Patterns Used

| Pattern | Used For | Where |
|---------|----------|-------|
| `extend-entity` | Add LLM fields to SystemMessage | moqui-ai `entity/AiEntities.xml` |
| `EnumerationType` + seed data | Categorize tool providers, AI service types | moqui-ai `data/AiEnumData.xml` |
| `SystemMessageType.consumeServiceName` | Route LLM requests to agent turn service | moqui-ai `data/AiData.xml` |
| `ServiceJob` + cronExpression | Queue poller | moqui-ai `data/AiData.xml` |
| `SECA` rules | CommunicationEvent → agent task trigger | moqui-ai `service/Ai.secas.xml` |
| `ArtifactGroup`/`ArtifactAuthz` | Agent user authorization | moqui-ai `data/AiSecurityData.xml` |
| Entity + seed data | Tool registry (`AiTool`) | moqui-ai `entity/AiEntities.xml` + `data/AiToolData.xml` |
