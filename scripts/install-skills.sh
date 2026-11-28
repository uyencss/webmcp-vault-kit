#!/usr/bin/env bash
# Symlink this repository's skills/* into ~/.claude/skills/, ~/.gemini/config/skills/, and ~/.codex/skills/.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CHECK_ONLY=0
CLAUDE_ONLY=0
ALL_AGENTS=0
FORCE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check) CHECK_ONLY=1; shift ;;
    --claude-only) CLAUDE_ONLY=1; shift ;;
    --all-agents) ALL_AGENTS=1; shift ;;
    --force) FORCE=1; shift ;;
    -h|--help)
      echo "usage: install-skills.sh [--check] [--claude-only] [--all-agents] [--force]"
      exit 0
      ;;
    *) echo "install-skills: unknown argument: $1" >&2; exit 2 ;;
  esac
done

SKILL_SOURCES=()
for dir in "$KIT_ROOT"/skills/*/; do
  [[ -f "$dir/SKILL.md" ]] && SKILL_SOURCES+=("${dir%/}")
done

DESTS=()
SINGLE_MODE=0
if [[ -n "${CLAUDE_SKILLS_DIR:-}" || "$CLAUDE_ONLY" -eq 1 ]]; then
  SINGLE_MODE=1
  DESTS+=("${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}")
else
  DESTS+=("$HOME/.claude/skills")
  if [[ "$ALL_AGENTS" -eq 1 || -d "$HOME/.gemini/config" || -d "$HOME/.gemini" ]]; then
    DESTS+=("${GEMINI_SKILLS_DIR:-$HOME/.gemini/config/skills}")
  fi
  if [[ "$ALL_AGENTS" -eq 1 || -d "$HOME/.codex" ]]; then
    DESTS+=("${CODEX_SKILLS_DIR:-$HOME/.codex/skills}")
  fi
fi

problems=0
for dest in "${DESTS[@]}"; do
  [[ "$CHECK_ONLY" -eq 0 ]] && mkdir -p "$dest"
  [[ "$SINGLE_MODE" -eq 0 ]] && echo "=== Destination: $dest ==="
  for src in "${SKILL_SOURCES[@]}"; do
    name="$(basename "$src")"
    target="$dest/$name"
    if [[ -L "$target" ]]; then
      current="$(readlink "$target")"
      resolved="$(cd "$dest" && cd "$current" 2>/dev/null && pwd || echo "$current")"
      if [[ "$current" == "$src" || "$resolved" == "$src" ]]; then
        echo "OK        $name"
        continue
      fi
      if [[ "$FORCE" -eq 1 && "$CHECK_ONLY" -eq 0 ]]; then
        rm -f "$target"
        ln -s "$src" "$target"
        echo "RELINKED  $name -> $target"
        continue
      fi
      echo "CONFLICT  $name -> symlink points at $current"
      problems=$((problems + 1))
      continue
    fi
    if [[ -e "$target" ]]; then
      if [[ "$FORCE" -eq 1 && "$CHECK_ONLY" -eq 0 ]]; then
        rm -rf "$target"
        ln -s "$src" "$target"
        echo "REPLACED  $name -> $target"
        continue
      fi
      echo "CONFLICT  $name -> $target exists and is not our symlink"
      problems=$((problems + 1))
      continue
    fi
    if [[ "$CHECK_ONLY" -eq 1 ]]; then
      echo "MISSING   $name ($dest)"
      problems=$((problems + 1))
      continue
    fi
    ln -s "$src" "$target"
    echo "LINKED    $name -> $target"
  done
done

echo "install-skills: ${#SKILL_SOURCES[@]} skill(s) in $KIT_ROOT/skills across ${#DESTS[@]} destination(s)"
[[ "$problems" -gt 0 ]] && exit 1
exit 0
