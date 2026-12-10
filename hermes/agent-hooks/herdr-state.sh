#!/bin/sh
# Report this Hermes session's state to Herdr so `herdr agent list` shows it and Office/rico-mode can see it.
# Usage: herdr-state.sh <idle|working|blocked>   (wired in ~/.hermes/config.yaml hooks:)
# Hooks run inside the shared Hermes gateway, whose HERDR_PANE_ID is the gateway's own pane, not the TUI's.
# So the pane is resolved from the payload session_id: every TUI process carries HERDR_PANE_ID and
# HERMES_TUI_ACTIVE_SESSION_FILE (a JSON file holding its current session_id). No match = no report.
# Never blocks Hermes: always prints {} and exits 0.
payload=$(cat 2>/dev/null)
state="${1:-}"
sid=$(printf '%s' "$payload" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
if [ -n "$state" ] && [ -n "$sid" ]; then
  pane=""
  for line in $(ps eww -ax -o command= 2>/dev/null | grep 'HERMES_TUI_ACTIVE_SESSION_FILE=' | grep 'HERDR_PANE_ID=' \
      | sed -n 's/.*HERDR_PANE_ID=\([^ ]*\).*HERMES_TUI_ACTIVE_SESSION_FILE=\([^ ]*\).*/\1,\2/p; s/.*HERMES_TUI_ACTIVE_SESSION_FILE=\([^ ]*\).*HERDR_PANE_ID=\([^ ]*\).*/\2,\1/p' | sort -u); do
    p="${line%%,*}"; f="${line#*,}"
    if [ -r "$f" ] && grep -q "\"$sid\"" "$f" 2>/dev/null; then pane="$p"; break; fi
  done
  if [ -n "$pane" ]; then
    herdr pane report-agent --source hermes --agent hermes --state "$state" "$pane" >/dev/null 2>&1 || true
  fi
fi
printf '{}\n'
exit 0
