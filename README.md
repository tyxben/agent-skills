# Claude Code Skills

Personal skills collection for Claude Code.

## Skills

| Skill | Description |
|-------|-------------|
| `ai-agent-dev` | AI Agent development (Claude SDK, LangChain, Custom) |
| `auto-dev-skill` | Auto development assistant |
| `blockchain-dev` | Blockchain development (Solana, Ethereum, Bitcoin) |
| `code-review-skill` | Code review with multi-language support |
| `requirement-analysis-skill` | Requirement analysis assistant |

## Installation

```bash
# Clone repo
git clone https://github.com/YOUR_USERNAME/claude-skills.git ~/claude-skills

# Create symlink
ln -s ~/claude-skills/skills ~/.claude/skills
```

## Structure

Each skill follows the progressive loading pattern:

```
skill-name/
├── SKILL.md           # Entry point (concise index)
└── reference/         # Detailed docs (loaded on demand)
    ├── topic-a.md
    └── topic-b.md
```

## License

MIT
