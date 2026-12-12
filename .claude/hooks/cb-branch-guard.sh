#!/usr/bin/env bash
# PreToolUse hook for Write|Edit|MultiEdit.
# Blocks edits to files INSIDE THIS REPO while on the base branch (use a worktree
# instead). Edits to paths OUTSIDE the repo root — global ~/.claude config, an
# external notes/worklog vault, /tmp — are not this repo's concern and pass through.
set -euo pipefail

# PreToolUse delivers the tool call as JSON on stdin (tool_input.file_path).
payload="$(cat 2>/dev/null || echo "")"

# Not in a git repo → nothing to guard.
root="$(git rev-parse --show-toplevel 2>/dev/null || echo "")"
[ -z "$root" ] && exit 0

# Only the base branch is guarded; on any other branch, allow.
base="$(ruby -ryaml -e 'puts((YAML.safe_load(File.read(ARGV[0])) rescue {}).dig("worktree","base") || "main")' "$root/.claude/cb.yml" 2>/dev/null || echo main)"
cur="$(git -C "$root" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")"
[ "$cur" = "$base" ] || exit 0

# Pull the target path out of the payload (file_path for Write/Edit/MultiEdit).
target="$(printf '%s' "$payload" | ruby -rjson -e 'd=(JSON.parse(STDIN.read) rescue {}); ti=d["tool_input"]||{}; print(ti["file_path"]||ti["path"]||"")' 2>/dev/null || echo "")"

# Unknown payload shape (no path) → fail open; never block what we cannot classify.
[ -z "$target" ] && exit 0

# Is the target inside the repo root? Compare CANONICAL paths so symlinks
# (/var → /private/var, symlinked checkouts) and not-yet-created files resolve
# correctly — realpath the repo root and the target's nearest existing ancestor.
inside="$(ruby -e '
  root, target = ARGV
  rp = (File.realpath(root) rescue File.expand_path(root))
  t  = File.expand_path(target, root)
  rest = []
  cur = t
  until File.exist?(cur)
    rest.unshift(File.basename(cur))
    parent = File.dirname(cur)
    break if parent == cur
    cur = parent
  end
  base_real = (File.realpath(cur) rescue cur)
  tp = rest.empty? ? base_real : File.join(base_real, *rest)
  print((tp == rp || tp.start_with?(rp + File::SEPARATOR)) ? "yes" : "no")
' "$root" "$target" 2>/dev/null || echo "no")"

if [ "$inside" = "yes" ]; then
  echo "cb: refusing to edit '$target' on base branch '$base'. Create a worktree with /cb:start or /cb:worktree." >&2
  exit 2
fi
exit 0
