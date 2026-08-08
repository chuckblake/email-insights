#!/bin/bash
# PreToolUse guard for Bash commands
# Reads hook JSON from stdin, checks command against safety patterns
# Exit 0 = allow, exit 2 = block

set -euo pipefail

HOOK_DATA=$(cat)

# Extract the command from the tool_input
COMMAND=$(echo "$HOOK_DATA" | python3 -c "
import sys, json
data = json.load(sys.stdin)
tool_input = data.get('tool_input', {})
print(tool_input.get('command', ''))
" 2>/dev/null || echo "")

if [ -z "$COMMAND" ]; then
  exit 0
fi

# --- Shared command classification ---
# The rspec and no-push-main guards must fire only on a REAL command — not on the
# trigger word ("rspec", "git push") appearing inside a heredoc body, a quoted
# argument, or a comment. Keep the classifier in a dedicated script so hook behavior
# is testable without editing this guard.
HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLASSIFY=$(printf '%s' "$COMMAND" | python3 "$HOOK_DIR/command-classifier.py" 2>/dev/null || echo "no no no no")
read -r RSPEC_REAL REAL_PUSH EXPLICIT_MAIN PUSH_DELETE PUSH_REF <<< "$CLASSIFY"

# --- Guard: rspec-via-agent (BLOCKING) ---
# Block a real direct `rspec` / `bundle exec rspec` invocation — must use bin/agent-rspec.
# (bin/agent-rspec itself is a distinct token and never trips this.)
if [ "$RSPEC_REAL" = "yes" ]; then
  echo "BLOCKED: Do not run rspec directly. Use bin/agent-rspec instead:" >&2
  echo "  bin/agent-rspec run spec/path   # Development (--fail-fast)" >&2
  echo "  bin/agent-rspec suite           # Full suite with db:test:prepare" >&2
  echo "  bin/agent-rspec baseline <name> # Baseline before work" >&2
  echo "  bin/agent-rspec post <name>     # Post-work comparison" >&2
  echo "  See /cb:agent-rspec for the full workflow." >&2
  exit 2
fi

# --- Guard: no-push-main (BLOCKING) ---
if [ "$REAL_PUSH" = "yes" ] && [ "$PUSH_DELETE" != "yes" ]; then
  CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
  if [ "$CURRENT_BRANCH" = "main" ] || [ "$EXPLICIT_MAIN" = "yes" ]; then
    # Allow tag pushes: exempt when the explicit ref is a known local tag.
    # git rev-parse --verify is exact-by-construction (no regex/glob surface).
    if [ -n "$PUSH_REF" ] && git rev-parse -q --verify "refs/tags/$PUSH_REF" >/dev/null 2>&1; then
      exit 0
    fi
    echo "BLOCKED: Do not push directly to main." >&2
    exit 2
  fi
fi

# --- Guard: rails-server ---
if echo "$COMMAND" | grep -qE 'bin/dev|rails\s+s\b|rails\s+server|puma'; then
  echo "Check if port 3000 is already in use before starting the server (lsof -i :3000)."
fi

exit 0
