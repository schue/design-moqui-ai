# Subproject References

## moqui-framework
- **Path**: `moqui-framework/`
- **Purpose**: Core Moqui ERP framework. Not modified.
- **Docs**: [moqui-framework-reference.md](moqui-framework-reference.md)

## moqui-mcp
- **Path**: `moqui-mcp/`
- **Purpose**: MCP server + agent runtime. Source of code to extract into moqui-ai.
- **Status**: Fully functional. Contains LLM client, agent turn loop, queue poller, CommEvent callback, SECA triggers.
- **Docs**: [moqui-mcp-architecture.md](moqui-mcp-architecture.md)

## moqui-ai
- **Path**: `moqui-ai/`
- **Purpose**: Target for extracted generic LLM/AI component.
- **Status**: Phase 1 scaffolding exists. Has component.xml, build.gradle, ProductStoreAiConfig entity, call#LlmChatCompletion service, enum/config seed data.
- **Docs**: [moqui-ai-planning.md](moqui-ai-planning.md)

## Key Architectural Decision: Tool Registry

moqui-ai uses a single `AiExposedService` entity for tool registry, with seed data registration. This was chosen after evaluating existing framework entities (`ArtifactGroup`, `ServiceJob`, `SystemMessageType`, `ServiceRegister`, `Enumeration`). See [moqui-framework-reference.md](moqui-framework-reference.md) for the full evaluation.

## moqui-pi
- **Path**: `moqui-pi/`
- **Purpose**: Empty submodule. Not directly relevant to this effort.

## pi-mono
- **Path**: `pi-mono/`
- **Purpose**: Pi coding agent (TypeScript). Used as reference for LLM patterns and agent design.
- **Not modified** as part of the moqui-ai extraction.

## Development Workflow

This project uses an iterative session-based workflow:
1. **AGENTS.md** — bootstrap instructions for each fresh agent session
2. **TASK_LIST.md** — single source of truth for progress (checkmarks)
3. **wiki/** — persistent architectural decisions and reference material
4. **qmd** — indexed search across all subprojects

Each session reads AGENTS.md, checks TASK_LIST.md, does the next chunk of work, and updates the wiki + task list before ending.
