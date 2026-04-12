# Subproject Reference Map

## In This Repository (design-moqui-pi)

| Directory | Role | Status |
|---|---|---|
| `moqui-framework/` | Moqui framework source (submodule) | Read-only reference |
| `pi-mono/` | Pi-Mono TypeScript agent framework (submodule) | Architecture reference |
| `moqui-mcp/` | Previous MCP implementation (submodule) | Reference + reusable patterns |
| `moqui-pi/` | Target component (submodule, currently empty) | **Build target** |
| `wiki/` | Research notes and integration docs | Living documentation |

## Key Files to Watch

### In moqui-framework
- `framework/src/main/groovy/org/moqui/impl/webapp/GroovyShellEndpoint.groovy` — existing shell to extend/constrain
- `framework/src/main/groovy/org/moqui/impl/service/runner/ScriptServiceRunner.java` — service runner pattern
- `framework/src/main/java/org/moqui/screen/ScreenRender.java` — screen rendering API
- `framework/src/main/groovy/org/moqui/impl/screen/ScreenTestImpl.groovy` — programmatic screen rendering
- `framework/entity/ResourceEntities.xml` — WikiPage/WikiSpace/DbResource entities
- `framework/src/main/resources/MoquiDefaultConf.xml` — service-type definitions

### In moqui-mcp
- `src/main/groovy/org/moqui/mcp/EnhancedMcpServlet.groovy` — HTTP transport
- `service/McpServices.xml` — screen rendering + semantic extraction logic
- `entity/AgentEntities.xml` — SystemMessage extensions, ProductStoreAiConfig
- `screen/macro/DefaultScreenMacros.mcp.ftl` — MCP render mode macros
- `service/Agent.secas.xml` — SECA-driven agent runtime

### In pi-mono
- `packages/coding-agent/docs/sdk.md` — SDK architecture (AgentSession, tools, events)
- `packages/coding-agent/docs/extensions.md` — extension API (events, tool registration)

## External References
- `~/src/moqui/moqui-mcp-orig/` — original MCP v1 (for comparison only)
