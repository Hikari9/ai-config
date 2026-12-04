#!/bin/bash
# settings-heal.sh: launchd job church.favor.settings-heal (WatchPaths) runs this when ~/.claude/settings.json changes.
# trail's wiring refresh (first session in each new worktree of a trail repo) rewrites its hook entries with 5 s
# timeouts and no hook-gate.sh wrapper. This puts the gates and 20 s timeouts back. Idempotent: no write when nothing
# changes, so its own write does not loop. Approved by Rico 2026-12-04 17:1x.
# Undo: launchctl bootout gui/$(id -u)/church.favor.settings-heal; rm ~/Library/LaunchAgents/church.favor.settings-heal.plist
F=$HOME/.claude/settings.json; J=/Users/rico/Git/ai-config/claude/hooks/settings-heal.jq; L=$HOME/.claude/hooks/settings-heal.log
for i in 1 2 3; do
  m=$(stat -f %m "$F"); T=$(mktemp "$F.heal.XXXXXX")
  if ! /usr/bin/jq -f "$J" "$F" > "$T" 2>/dev/null || ! /usr/bin/jq -e . "$T" >/dev/null 2>&1; then rm -f "$T"; exit 0; fi
  if [ "$(/usr/bin/jq -S -c . "$F")" = "$(/usr/bin/jq -S -c . "$T")" ]; then rm -f "$T"; exit 0; fi
  chmod 644 "$T"
  if [ "$(stat -f %m "$F")" = "$m" ]; then mv "$T" "$F" && echo "$(date '+%F %T') healed" >> "$L"; exit 0; fi
  rm -f "$T"; sleep 1
done
