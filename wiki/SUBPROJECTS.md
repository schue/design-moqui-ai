# Subproject References

## moqui-framework
- **Path**: `/workspace/moqui-framework`
- **Purpose**: Core Moqui ERP framework. Not modified.
- **Docs**: [moqui-framework-reference.md](moqui-framework-reference.md)

## moqui-mcp
- **Path**: `/workspace/moqui-mcp`
- **Purpose**: MCP server + agent runtime. Source of code to extract into moqui-ai.
- **Docs**: [moqui-mcp-architecture.md](moqui-mcp-architecture.md)

## moqui-ai
- **Path**: `/workspace/moqui-ai`
- **Purpose**: Target for extracted generic LLM/AI component. Currently empty.
- **Docs**: [moqui-ai-planning.md](moqui-ai-planning.md)

## Key Architectural Decision: Tool Registry

moqui-ai uses a single `AiTool` entity for tool registry, with seed data registration. This was chosen after evaluating existing framework entities (`ArtifactGroup`, `ServiceJob`, `SystemMessageType`, `ServiceRegister`, `Enumeration`). See [moqui-framework-reference.md](moqui-framework-reference.md) for the full evaluation.

## moqui-pi
- **Path**: `/workspace/moqui-pi`
- **Purpose**: Empty submodule. Not directly relevant to this effort.

## pi-mono
- **Path**: `/workspace/pi-mono`
- **Purpose**: Pi coding agent (TypeScript). Used as the development harness.
- **Not modified** as part of the moqui-ai extraction.
