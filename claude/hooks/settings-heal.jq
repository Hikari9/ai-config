# Reapply rico's hook layout after trail's wiring refresh resets it (see settings-heal.sh).
def gate($p): if (.command|test("hook-gate")) then . else .command = ("\"$HOME/.claude/hooks/hook-gate.sh\" " + $p + " " + .command) end;
.hooks |= with_entries(.value |= map(.hooks |= map(
  (if (.command|test("\" pre-bash [|][|] exit 0$")) then gate("ship")
   elif (.command|test("\" tool-savings [|][|] exit 0$")) then gate("nooffice")
   elif (.command|test("\" (pre-edit|post-edit) [|][|] exit 0$")) then gate("trailrepo")
   else . end)
  | (if .timeout == 5 then .timeout = 20 else . end)
)))
