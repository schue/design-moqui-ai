# Moqui Framework Integration Points

## Source
`moqui-framework/` submodule — Java/Groovy ERP framework.

## Service Engine
- **Service types**: inline, entity-auto, script, java, remote-json-rpc, remote-rest
- **ServiceRunner interface**: `init()`, `runService()`, `destroy()` — custom service types can be added
- **ScriptServiceRunner**: pushes context, runs Groovy scripts, collects results from context
- **SECAs**: Service ECA rules — intercept before/after service calls with conditions and actions
- **Service definition XML**: declares in/out parameters, authenticate, transaction settings

## Screen System (Critical — from moqui-mcp learnings)
- **ScreenRender interface**: `rootScreen()`, `screenPath()`, `renderMode()`, `render()`
- Screens enforce **role-based access** — the most complete protection model
- Screens can be rendered programmatically (no HTTP request required)
- **ScreenTestImpl** / **ScreenTest** — test harness for programmatic screen rendering
- **WebFacadeStub** — stub WebFacade for rendering outside HTTP context

## GroovyShell (Existing — to be extended)
- **GroovyShellEndpoint**: WebSocket endpoint, per-session ExecutionContext
- Currently: unrestricted GroovyShell with `disableAuthz()` — full system access
- Permission: `GROOVY_SHELL_WEB`
- Session lifecycle: open → message eval (single-threaded) → close
- Key pattern: `registerEci()` / `deregisterEci()` binds ExecutionContext to executor thread

## Content / Wiki System
- **DbResource**, **WikiPage**, **WikiSpace** entities for storing documents
- **ContentResourceReference**: `content://` scheme for entity-backed content
- Wiki pages support Markdown, FTL templates
- Already used in moqui-mcp for storing MCP prompts and screen documentation

## Security Model
- **ArtifactExecutionFacade**: tracks authorization per artifact (entity, service, screen)
- **disableAuthz()** / **enableAuthz()**: temporary auth bypass (used carefully)
- **UserFacade**: push/pop user context for impersonation
- **ArtifactAuthzCheckView**: query what entities/services a user can access

## ElasticSearch / OpenSearch
- **ElasticFacade**: built-in integration for indexing and search
- **ElasticEntityFind**: query entities through ES
- Relevant for: vector search over prompts, tools, session history, documents

## Entity Engine
- XML-defined entities with automatic CRUD
- **EntityEcaRule**: ECA rules on entity operations
- **extend-entity**: extend existing entities with additional fields
- View entities for complex queries
