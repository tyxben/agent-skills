---
name: ai-agent-dev
description: AI Agent development assistant. Use when building autonomous agents, multi-agent systems, or LLM-powered applications. Covers Claude SDK, LangChain/LangGraph, and custom frameworks.
---

# AI Agent Development

## Development Flow

```
1. Define Purpose → What task? Tools needed? Single/Multi-agent?
2. Choose Framework → See framework selection below
3. Implement → Read framework-specific reference
4. Add Safety → Validation, filtering, rate limits
5. Evaluate → Test completion, efficiency, edge cases
```

## When to Read References

### By Framework (pick one)
| Framework | Read |
|-----------|------|
| Claude Agent SDK | `reference/frameworks/claude-sdk.md` |
| LangChain/LangGraph | `reference/frameworks/langchain.md` |
| Custom from scratch | `reference/frameworks/custom.md` |

### By Concept (as needed)
| Topic | Read |
|-------|------|
| Agent patterns (ReAct, Plan-Execute) | `reference/concepts/patterns.md` |
| Tool/Function design | `reference/concepts/tools.md` |
| Memory management | `reference/concepts/memory.md` |
| Multi-agent orchestration | `reference/concepts/orchestration.md` |

### For Integration
| Need | Read |
|------|------|
| RAG implementation | `reference/integration/rag.md` |
| Evaluation & testing | `reference/integration/eval.md` |
| Multi-model routing | `reference/integration/multi-model.md` |

## Framework Selection

| Need | Recommended |
|------|-------------|
| Quick prototype | LangChain |
| Production reliability | Claude Agent SDK |
| Complex workflows | LangGraph |
| Maximum control | Custom Framework |
| Multi-model support | LangChain / LiteLLM |
| Minimal dependencies | Custom |

## Agent Types

| Type | Description | Use Case |
|------|-------------|----------|
| ReAct | Reason + Act loop | Research assistant |
| Plan-Execute | Plan then execute | Code generator |
| Reflexion | Self-reflection | Problem solver |
| Multi-Agent | Specialized collaboration | Software team |
| Hierarchical | Manager delegates | Complex projects |

## Safety Checklist

- [ ] Input validation
- [ ] Output filtering
- [ ] Rate limiting
- [ ] Tool permission scoping
- [ ] Human-in-the-loop checkpoints

## When to Ask User

- [ ] API key or credential handling
- [ ] External service integration
- [ ] Cost-sensitive operations
- [ ] Agent autonomy boundaries
- [ ] Data privacy concerns

## Output Format

```markdown
## Implementation

### Architecture
[Single Agent / Multi-Agent / Graph]

### Components
| Component | Purpose |
|-----------|---------|
| `agent.py` | Main agent logic |
| `tools.py` | Tool definitions |

### Key Design Decisions
- [Decision and why]

### Safety Measures
- [Implemented safeguards]

### Usage Example
[Code snippet]
```
