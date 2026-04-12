# Pi-Mono Architecture Reference

## Source
`pi-mono/` submodule — TypeScript agent framework.

## Key Concepts for Moqui Pi Mapping

| Pi-Mono Concept | Description | Moqui Pi Candidate |
|---|---|---|
| **AgentSession** | Manages agent lifecycle, message history, model state, compaction, event streaming | Moqui entity-backed session (moquiPiSession) |
| **Extension (ExtensionAPI)** | Plugin system: registers tools, subscribes to events, adds commands | SECA/ECA rules + Groovy tool registry |
| **Tool (defineTool / registerTool)** | LLM-callable function with typed parameters (TypeBox schema) | Moqui service definitions (XML) exposed as tools |
| **ResourceLoader** | Discovers extensions, skills, prompts, themes from filesystem paths | Moqui Content entities + component resource loading |
| **Skill** | Named instruction set (SKILL.md) injected into context | Content entity or WikiPage storing instruction documents |
| **SessionManager** | Tree-structured session persistence (JSONL with id/parentId) | Entity-based session + message log with branching |
| **Compaction** | Summarizes conversation history to manage context window | Service that summarizes PiSessionMessage history |
| **Events** | Lifecycle hooks: tool_call, tool_result, agent_start/end, etc. | SECAs on pi services; ECAs on Content entity changes |
| **System Prompt** | Composed from skills, context files, tool descriptions | Generated from skills, tool metadata, screen docs |

## Extension Event Lifecycle (maps to Moqui ECA)
```
prompt → before_agent_start → agent_start
  → turn_start → context → before_provider_request
    → tool_execution_start → tool_call → tool_result → tool_execution_end
  → turn_end
→ agent_end
```

## Key SDK Patterns
- `createAgentSession()` factory with ResourceLoader, model, tools, session manager
- Tools defined via `defineTool()` with TypeBox schemas → `execute()` returns content array
- Extensions export `default function(pi: ExtensionAPI)` — register tools, subscribe to events
- `pi.on("tool_call", ...)` can **block** tool execution (permission gate)
- `pi.on("tool_result", ...)` can **modify** results (audit, transform)
- `pi.sendMessage()` injects messages with delivery modes: steer, followUp, nextTurn
