# CLAUDE.md

@AGENTS.md

## Claude Code specifics

- The `/learn` skill in `.claude/skills/` and the subagents in `.claude/agents/` are generated copies. Edit `.agents/` instead, then run `python scripts/sync_agents.py`.
- The background steps of `/learn` run as saved workflows in `.claude/workflows/` (`learn-research`, `learn-lesson`, `learn-audit-prep`, `learn-audit-grade`). These are written by hand and only work in Claude Code. After `learn-lesson`, execute the lab locally and render diagrams before finishing; after `learn-audit-grade`, save the gradings it returns and run `python scripts/audit_tools.py finalize`.
- Model per tier: planning is `opus` and routine is `sonnet` (`.agents/targets.yml`).
