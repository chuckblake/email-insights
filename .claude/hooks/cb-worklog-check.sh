#!/usr/bin/env bash
# Stop hook: if cb.yml worklog.enabled and the session touched tracked files,
# emit a reminder to run /cb:work-log. Never blocks (always exit 0).
set -euo pipefail
enabled="$(ruby -ryaml -e 'puts((YAML.safe_load(File.read(".claude/cb.yml")) rescue {}).dig("worklog","enabled").to_s)' 2>/dev/null || echo false)"
if [ "$enabled" = "true" ] && ! git diff --quiet 2>/dev/null; then
  echo "cb: significant changes detected — consider /cb:work-log."
fi
exit 0
