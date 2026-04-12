# Moqui MCP (Previous Effort) — Lessons Learned

## Source
`moqui-mcp/` submodule — MCP server component, the direct predecessor.

## What Worked
1. **Screen-based interaction**: Screens provide the most complete RBAC protection. The `ScreenRender` API allows programmatic rendering without HTTP.
2. **Self-guiding narrative screens**: ARIA-style accessibility tree output gives LLMs structured, actionable screen state.
3. **Moqui authentication reuse**: Using Moqui's built-in auth (MoquiAuthFilter) instead of custom token management.
4. **Wiki-based instruction storage**: Using WikiPage/WikiSpace entities for dynamic prompts.
5. **SECA-based agent runtime**: Agent.secas.xml intercepts SystemMessage changes to trigger LLM processing.

## What Didn't Work / Lessons
1. **MCP protocol overhead**: Full MCP protocol implementation was complex; the protocol itself isn't the value — the constrained execution environment is.
2. **Unconstrained GroovyShell**: The existing GroovyShellEndpoint runs with `disableAuthz()` — no security boundary.
3. **Tool proliferation**: Many XML service files for individual tools became hard to maintain.
4. **No compaction/session management**: Conversations grew unbounded; no context window management.

## Key Architecture from moqui-mcp-2
```
EnhancedMcpServlet (HTTP/SSE transport)
  → McpServices.mcp#ToolsCall (dispatch)
    → McpServices.execute#ScreenAsMcpTool (screen rendering + semantic extraction)
    → McpServices.mcp#BrowseScreens (discovery)
    → McpServices.mcp#GetScreenDetails (form/field metadata)
```

## Reusable Components
- **Screen semantic state extraction** (convertToAriaTree, convertToCompactFormat) — the ARIA tree builder is valuable
- **Agent entity model** (ProductStoreAiConfig, SystemMessage extensions) — proven entity design
- **Screen macro overrides** (DefaultScreenMacros.mcp.ftl) — custom render mode for MCP output
- **Permission seed data** (McpSecuritySeedData.xml) — artifact group patterns

## Key Insight from AGENTS.md
> "An object should be exposed into the GroovyShell environment that allows an agent easy access to Moqui screens but constrained to their logged in user role when executed."

This is the core idea of moqui-pi: a **constrained GroovyShell** with:
- ExecutionContext bound to logged-in user
- Tool objects that wrap service/entity/screen access through Moqui security
- No `disableAuthz()` — all operations go through normal artifact authz
