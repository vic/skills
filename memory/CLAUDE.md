# Global Agent Instructions

## CodeGraph (Structural Queries First)

When a CodeGraph MCP server (`codegraph_*`) is configured, prefer it over raw grep for structural questions:

| Question | Tool |
|---|---|
| Where is `X` defined? | `codegraph_search` |
| What calls `Y`? | `codegraph_callers` |
| What does `Y` call? | `codegraph_callees` |
| What breaks if I change `Z`? | `codegraph_impact` |
| Signature / source / docstring | `codegraph_node` |
| Focused context for a task | `codegraph_context` |
| Survey an unfamiliar module | `codegraph_explore` |
| Files under `path/` | `codegraph_files` |

Trust AST-parsed CodeGraph results; use `rg`/`Read` for literal strings, comments, and log messages. Wait ~500 ms after editing a file before re-querying.

@RTK.md
