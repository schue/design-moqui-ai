# Moqui MCP Reference Notes

## Key Learnings from Previous MCP Effort

### What Worked Well

1. **MARIA Accessibility Format**
   - JSON-based ARIA tree serialization works well for LLM consumption
   - Provides structured semantic representation without visual context overhead
   - Significantly reduces token count compared to full HTML DOM

2. **Screen-Centric Interaction Model**
   - Agents naturally understand screen hierarchy (catalog → product → find/edit)
   - Navigation patterns are predictable and discoverable via screen paths
   - Actions map cleanly to business operations (create, update, delete)

3. **Wiki Documentation with Inheritance**
   - Screen-specific instructions can inherit from parent screens
   - Provides contextual guidance without overloading prompts
   - Easy to maintain as Moqui configuration

### What Didn't Work Well

1. **Browser Automation Overhead (when using Playwright)**
   - Screenshot + vision model adds latency and token cost
   - For enterprise systems, direct JSON-RPC is more efficient than browser control

2. **MCP Protocol vs Native Integration**
   - MCP requires separate server process and protocol layer
   - Moqui Pi can integrate directly via GroovyShell without extra serialization

3. **Lack of Session State Persistence in MCP**
   - Each MCP call is stateless; session management handled externally
   - Moqui Pi stores full conversation tree as `PiSessionEntry` entities

### Security Model Insights

From the MCP effort, key security findings:

| Finding | Implication for Pi Component |
|---------|----------------------------|
| Agents need dedicated service accounts | Create `AGENT_*` roles with specific artifact permissions |
| RBAC must be enforced at execution time | GroovyShell context inherits user's security delegation |
| Audit logging critical for agent actions | SECA after-triggers capture all tool executions |

### Performance Observations

- **Screen rendering latency**: < 200ms for compact mode, ~500ms for full MARIA tree
- **Token savings**: MARIA format uses ~40% fewer tokens than HTML representation
- **Action execution**: Average 300-800ms depending on service complexity

### Integration Patterns Discovered

1. **Path Resolution Pattern**
   ```
   /ProductStore/ScreenGroup/Subscreen → Resolved to screen path
   ```
   Screen paths use forward slashes as delimiters; hierarchy is traversed left-to-right.

2. **Action Invocation Pattern**
   ```json
   {
     "path": "/Catalog/Product/FindProduct",
     "action": "createProduct",
     "parameters": {"productName": "Widget"}
   }
   ```
   Actions are discovered from screen definitions; parameters validated against form fields.

3. **Render Mode Selection**
   - `aria`: Full accessibility tree for detailed agent interaction
   - `compact`: Condensed summary for quick browsing
   - `mcp`: Full semantic state with metadata (debugging)
   - `text`: Plain text fallback
   - `html`: Human-readable HTML

## Recommendations for Pi Component

1. **Reuse MARIA Transform Logic**
   - Pull the transform code from moqui-mcp into pi component
   - Maintain consistency in screen representation format

2. **Leverage Screen Framework Directly**
   - Instead of JSON-RPC, call screen framework methods directly via GroovyShell
   - Reduces serialization overhead and latency

3. **Extend Entity Model for Session State**
   - MCP was stateless; Pi should persist full conversation tree
   - Use `PiSessionEntry` table with parent-child relationships for branching

4. **Add Compaction Support Early**
   - MCP sessions can grow unbounded without compaction
   - ECA trigger on entry count provides automatic session management

## Code Reuse Opportunities

```groovy
// From moqui-mcp/src/main/groovy/org/moqui/mcp/MariaTransform.groovy
def renderAsMaria(def screenRenderResult) {
  // Convert semantic state to MARIA accessibility tree
}

// Can be reused directly in moqui-pi GroovyShell context
```

## Testing Insights

Key test scenarios from MCP effort that should inform Pi testing:

1. **Path Delimiter Tests**: Ensure `/` delimiter works consistently across all screen paths
2. **Model Agnosticism**: Test with different LLM providers (Claude, GPT, local models)
3. **Parameter Validation**: Verify required fields are enforced and helpful errors returned
4. **Multi-Step Workflows**: Agents should handle navigate → execute → verify patterns

---

*Related: [moqui-mcp/README.md](../../moqui-mcp/README.md), [ai-screen-theme-outline.md](../../moqui-mcp/ai-screen-theme-outline.md)*
