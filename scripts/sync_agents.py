"""Generate tool-specific agent files from the tool-neutral sources in .agents/.

Sources:
  .agents/skills/<skill>/...   skills (Agent Skills format, SKILL.md)
  .agents/roles/<role>.md      sub-agent roles: name, description, tier, capabilities, body
  .agents/targets.yml          per-tool paths, models per tier, tool names per capability

Outputs (do not edit by hand, they are overwritten):
  <target skills_dir>/<skill>/...   a copy of each skill, for tools that need their own copy
  <target agents_dir>/<role>.md     each role in the tool's subagent format

Usage:
  python scripts/sync_agents.py           write the generated files
  python scripts/sync_agents.py --check   report drift without writing (exit 1 on drift)
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import yaml

from kb_common import REPO_ROOT, split_raw, use_utf8_console

AGENTS_SRC = REPO_ROOT / ".agents"
NOTICE = "<!-- Generated from {src} by scripts/sync_agents.py. Edit the source, not this file. -->"
TIERS = ("planning", "routine")
CAPABILITIES = ("read", "search", "find", "web_search", "web_fetch")


class SyncError(Exception):
    pass


def load_targets() -> dict:
    data = yaml.safe_load((AGENTS_SRC / "targets.yml").read_text(encoding="utf-8")) or {}
    targets = data.get("targets") or {}
    for name, t in targets.items():
        for tier in TIERS:
            if not (t.get("models") or {}).get(tier):
                raise SyncError(f"targets.yml: {name} has no model for tier '{tier}'")
        if t.get("format") not in ("claude", "antigravity"):
            raise SyncError(f"targets.yml: {name} has unknown format '{t.get('format')}'")
    return targets


def load_role(path: Path) -> tuple[dict, str]:
    raw, body = split_raw(path.read_text(encoding="utf-8"))
    meta = yaml.safe_load(raw) or {}
    for key in ("name", "description", "tier", "capabilities"):
        if key not in meta:
            raise SyncError(f"{path.relative_to(REPO_ROOT).as_posix()}: missing '{key}'")
    if meta["name"] != path.stem:
        raise SyncError(f"{path.name}: name '{meta['name']}' must match the filename")
    if meta["tier"] not in TIERS:
        raise SyncError(f"{path.name}: tier must be one of {TIERS}")
    unknown = set(meta["capabilities"]) - set(CAPABILITIES)
    if unknown:
        raise SyncError(f"{path.name}: unknown capabilities {sorted(unknown)}")
    return meta, body


def frontmatter(fields: dict) -> str:
    dumped = yaml.safe_dump(fields, allow_unicode=True, sort_keys=False, width=10_000)
    return f"---\n{dumped}---\n"


def render_role(meta: dict, body: str, target: dict, src: str) -> str:
    model = target["models"][meta["tier"]]
    # A capability mapped to null has no tool in that target and is left out.
    tools = [target["tools"][c] for c in meta["capabilities"] if target["tools"].get(c)]
    if target["format"] == "claude":
        fields = {"name": meta["name"], "description": meta["description"], "tools": ", ".join(tools), "model": model}
    else:  # antigravity
        fields = {"name": meta["name"], "description": meta["description"], "subagent": True, "model": model, "tools": tools}
    return frontmatter(fields) + "\n" + NOTICE.format(src=src) + "\n" + body


def with_notice(text: str, src: str) -> str:
    """Put the generated-file notice after the frontmatter (SKILL.md must start with ---)."""
    notice = NOTICE.format(src=src)
    if text.startswith("---\n"):
        end = text.index("\n---\n", 4) + len("\n---\n")
        return text[:end] + notice + "\n" + text[end:]
    return notice + "\n\n" + text


def planned_files() -> dict[Path, str]:
    """Every generated file and the exact content it should have."""
    targets = load_targets()
    roles = sorted((AGENTS_SRC / "roles").glob("*.md"))
    skills = sorted(p for p in (AGENTS_SRC / "skills").iterdir() if p.is_dir())
    out: dict[Path, str] = {}
    for target in targets.values():
        if target.get("agents_dir"):
            for role in roles:
                meta, body = load_role(role)
                src = role.relative_to(REPO_ROOT).as_posix()
                out[REPO_ROOT / target["agents_dir"] / role.name] = render_role(meta, body, target, src)
        if target.get("skills_dir"):
            for skill in skills:
                for f in sorted(skill.rglob("*")):
                    if f.is_file():
                        src = f.relative_to(REPO_ROOT).as_posix()
                        text = f.read_text(encoding="utf-8")
                        if f.suffix == ".md":
                            text = with_notice(text, src)
                        out[REPO_ROOT / target["skills_dir"] / f.relative_to(AGENTS_SRC / "skills")] = text
    return out


def managed_dirs() -> list[Path]:
    targets = load_targets()
    dirs = []
    for t in targets.values():
        if t.get("agents_dir"):
            dirs.append(REPO_ROOT / t["agents_dir"])
        if t.get("skills_dir"):
            dirs.extend(REPO_ROOT / t["skills_dir"] / p.name for p in (AGENTS_SRC / "skills").iterdir() if p.is_dir())
    return dirs


def drift() -> list[str]:
    """Differences between the generated files on disk and what the sources produce."""
    problems = []
    planned = planned_files()
    for path, text in planned.items():
        rel = path.relative_to(REPO_ROOT).as_posix()
        if not path.exists():
            problems.append(f"{rel} is missing (run python scripts/sync_agents.py)")
        elif path.read_text(encoding="utf-8") != text:
            problems.append(f"{rel} differs from its source (edit .agents/, then run python scripts/sync_agents.py)")
    for d in managed_dirs():
        if d.exists():
            for f in d.rglob("*"):
                if f.is_file() and f not in planned:
                    problems.append(f"{f.relative_to(REPO_ROOT).as_posix()} has no source in .agents/ (delete it or add a source)")
    return problems


def write_all() -> list[str]:
    planned = planned_files()
    for d in managed_dirs():  # remove generated files whose source is gone
        if d.exists():
            for f in d.rglob("*"):
                if f.is_file() and f not in planned:
                    f.unlink()
    written = []
    for path, text in planned.items():
        if not path.exists() or path.read_text(encoding="utf-8") != text:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8", newline="\n")
            written.append(path.relative_to(REPO_ROOT).as_posix())
    return written


def main() -> int:
    use_utf8_console()
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="report drift without writing; exit 1 on drift")
    args = parser.parse_args()
    try:
        if args.check:
            problems = drift()
            for p in problems:
                print(f"  - {p}")
            print("Agent files: " + ("out of date" if problems else "in sync"))
            return 1 if problems else 0
        written = write_all()
    except SyncError as exc:
        print(f"sync_agents: {exc}", file=sys.stderr)
        return 1
    for w in written:
        print(f"wrote {w}")
    print(f"sync_agents: {len(written)} file(s) updated, {len(planned_files())} generated in total")
    return 0


if __name__ == "__main__":
    sys.exit(main())
