# AGENTS.md — Moqui AI Tooling Development Guide

## Quick Start

1. Read this file completely
2. Run `qmd update` to refresh the index
3. Read `TASK_LIST.md` — this is the single source of truth for progress
4. Read `wiki/` files for architectural decisions and reference material
5. Do the next unchecked task
6. Before context runs out: update TASK_LIST.md checkmarks and wiki if decisions changed

## Project Goal

Extract the LLM/AI runtime from `moqui-mcp` into a clean `moqui-ai` component, then build mono-pi inspired AI tooling for Moqui. The first working milestone: **Moqui service that sends/receives OpenAI LLM calls via SystemMessage**.

## Constraints

- **No Java, no Postgres, no running Moqui server** in this environment
- Work is planning, code sketching, and wiki updates only
- All code sketches go into `moqui-ai/` as actual files (XML entities, services, data)
- Validate XML structure by eye — cannot load-test

## Repository Layout

```
design-moqui-ai/
├── AGENTS.md              ← YOU ARE HERE (bootstrap instructions)
├── ROUGH_PLAN.md          ← High-level vision (1 paragraph)
├── PLAN.md                ← Detailed strategy (architecture table, phases, decisions)
├── TASK_LIST.md           ← Single source of truth for task progress
├── Makefile               ← Automation targets (plan, tasks, all)
├── wiki/                  ← Persistent knowledge base
│   ├── SUBPROJECTS.md         Subproject paths, roles, links
│   ├── moqui-ai-planning.md   Architecture: entity-driven tool registry, dispatch model
│   ├── moqui-framework-reference.md  Framework entities evaluated, patterns used
│   └── moqui-mcp-architecture.md     What moves to moqui-ai, what stays, what deletes
├── moqui-ai/              ← Target component (being built)
│   ├── component.xml
│   ├── build.gradle
│   ├── entity/AiEntities.xml
│   ├── service/AiServices.xml
│   └── data/              ← Seed data files
├── moqui-mcp/             ← Source of code to extract (runs as-is today)
├── moqui-framework/       ← Core framework (not modified)
└── pi-mono/               ← Pi coding agent (reference for patterns, not modified)
```

## QMD Collections

Four collections are pre-configured:

| Collection | Purpose |
|-----------|---------|
| `moqui-framework` | Framework entity/service definitions, patterns |
| `moqui-mcp` | Current agent code to extract |
| `pi-mono` | Pi AI patterns for inspiration |
| `wiki` | Our architectural decisions and references |

Use `qmd query "<query>" -c <collection>` to search. Use `--no-rerank` for speed.

## Phase Overview

| Phase | What | Status |
|-------|------|--------|
| **Phase 1** | LLM Plumbing — send prompt, get response via SystemMessage | 🟡 In Progress |
| **Phase 2** | Tool Processing — agent turn loop with service-derived tools | 🔲 Not Started |
| **Phase 3** | Prompt Service Engine — `type="prompt"` services | 🔲 Not Started |
| **Phase 4** | Refactor moqui-mcp to depend on moqui-ai | 🔲 Not Started |
| **Phase 5** | Cleanup & Hardening | 🔲 Not Started |

## Session Workflow

### Starting a Session
1. Read AGENTS.md
2. `qmd update && qmd embed` (refresh if files changed)
3. Read TASK_LIST.md — find the first unchecked task
4. Read relevant wiki pages and source files
5. Begin work

### During a Session
- Make code changes in `moqui-ai/`
- Update TASK_LIST.md checkmarks as tasks complete
- If you make architectural decisions, update wiki pages
- Use `qmd query` to find patterns in existing code

### Ending a Session
- Update TASK_LIST.md with current progress
- Update wiki if any decisions changed
- Note any blockers or open questions at the bottom of TASK_LIST.md
- Commit all changes

## Key Architectural Decisions (Summary)

1. **Every tool IS a Moqui service** — dispatch via `ec.service.sync().name(tool.serviceName)`
2. **AiExposedService entity** for tool registry — entity-driven, not classpath-scanned
3. **SystemMessage** as async backbone — `SystemMessageType.consumeServiceName` routes to services
4. **Authorization via standard Moqui security** — `internalLoginUser()` for impersonation
5. **No framework modifications** — moqui-framework source is untouched
6. **Dependency direction**: moqui-ai → framework only; moqui-mcp → moqui-ai + framework

## Current State of moqui-ai

### Already Exists
- `component.xml` — valid, loads entities/services/data
- `build.gradle` — standard Moqui component build
- `entity/AiEntities.xml` — `ProductStoreAiConfig` entity
- `service/AiServices.xml` — `call#LlmChatCompletion` (working HTTP client)
- `data/AiEnumData.xml` — AI service type enums
- `data/AiConfigData.xml` — Default AI config (llama.cpp on crunchy)

### Still Needed for Phase 1
- SystemMessage `extend-entity` with LLM fields
- SystemMessageType seed data (SmtyLlmRequest, SmtyLlmResponse)
- Poller ServiceJob seed data
- `submit#LlmTask` service
- `poll#TaskQueue` service
- `callback#CommunicationEvent` service
- Security data (agent user/group/authz)
- SECA rules
- Component.xml update to load all new data files

## File Conventions

- Entities: `moqui-ai/entity/AiEntities.xml`
- Services: `moqui-ai/service/AiServices.xml` (core), `moqui-ai/service/AiToolServices.xml` (tools)
- Data: `moqui-ai/data/AiEnumData.xml`, `moqui-ai/data/AiConfigData.xml`, etc.
- SECA: `moqui-ai/service/Ai.secas.xml`
- All XML uses Moqui XSD namespace declarations
- Services use inline `<script><![CDATA[ ... ]]></script>` for Groovy logic
