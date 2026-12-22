#!/bin/bash
# hook-gate.sh <profile> <command...>
# Cheap pre-filter in front of an expensive hook (node/python spawn = 80-500ms under load).
# Reads the hook payload once with builtins (no fork). If the profile says the hook can not
# act on this payload, exit 0 with no output (what the hook itself would print). Otherwise
# exec the real hook with the same payload on stdin, so exit code and stderr pass through.
#
# Profiles are SUPERSETS of what the hook acts on: a false "run" only costs time, a false
# "skip" would disable the hook. hook-gate.test.sh enforces this against the real guard.
#   keyguard : rock-key-guard.mjs   (Bash / Read / Grep / mcp__rock-mcp__*)
#   ship     : trail pre-bash       (commit/push/gh pr, skills, keep, timeout, trail hook scripts, gate files)
#   trailrepo: trail pre-edit / post-edit (repo has .trail/ up the tree, or personal trail notes for its origin)
#   nooffice : run unless this is an Office executor (OFFICE_DISPATCH_ID set)
profile=$1; shift
IFS= read -r -d '' payload || true
shopt -s nocasematch

run() { exec "$@" <<<"$payload"; }

case $profile in
  nooffice)
    [[ -n ${OFFICE_DISPATCH_ID:-} ]] && exit 0
    run "$@" ;;
  keyguard)
    ti=${payload#*'"tool_input"'}
    case $ti in
      *env*|*export*|*declare*|*typeset*|*authoriz*|*token*|*secret*|*passw*|*apikey*|*api?key*|*favor.church*|*rock*|*userlogin*|*/proc/*) run "$@" ;;
      # a bare `set` statement dumps the environment: word `set` followed by a quote, ; & | space or the \n escape
      *set[\"\;\&\|\ \\]*) run "$@" ;;
    esac
    exit 0 ;;
  ship)
    ti=${payload#*'"tool_input"'}
    case $ti in
      *commit*|*push*|*gh*pr*|*skills*|*keep*|*timeout*|*hook*|*.claude/helpers*|*claude/*.js*) run "$@" ;;
    esac
    # trail reads the command without line continuations, quotes and backslashes (sk""ills, com\mit), so look for the same
    # words split by those. In the JSON text a continuation is three backslashes and an n. A \u escape could spell anything,
    # and this regex slows down on long text, so both run the hook.
    (( ${#ti} > 4000 )) && run "$@"
    q='(\\\\\\n|["'"'"'\\])*'
    re="c${q}o${q}m${q}m${q}i${q}t|p${q}u${q}s${q}h|g${q}h.*p${q}r|s${q}k${q}i${q}l${q}l${q}s|k${q}e${q}e${q}p|t${q}i${q}m${q}e${q}o${q}u${q}t|h${q}o${q}o${q}k"
    re="$re|\.${q}c${q}l${q}a${q}u${q}d${q}e${q}/${q}h${q}e${q}l${q}p${q}e${q}r${q}s|c${q}l${q}a${q}u${q}d${q}e${q}/.*\.${q}j${q}s|[\\]u"
    [[ $ti =~ $re ]] && run "$@"
    # a live gate file for this session means the skills guard may act (trail pre-bash.js gateFilePathFast reads only
    # its own session's file). Listing the whole sessions folder cost 80 ms of CPU per Bash call at 37,000 files, so
    # that is only the fallback for a payload whose session id can not be read or is not a plain name.
    head=${payload%%'"tool_input"'*}; id=${head#*'"session_id":"'}
    if [[ $id != "$head" ]]; then
      id=${id%%'"'*}
      if [[ $id =~ ^[A-Za-z0-9_-][A-Za-z0-9._-]{0,127}$ ]]; then
        [[ -e ${TRAIL_HOME:-$HOME/.trail}/sessions/$id.gate.json ]] && run "$@"
        exit 0
      fi
    fi
    for f in "${TRAIL_HOME:-$HOME/.trail}"/sessions/*.gate.json; do
      [[ -e $f ]] && run "$@"
      break
    done
    exit 0 ;;
  trailrepo)
    # trail pre-edit / post-edit act only where trail keeps notes (learningsOnTouch -> keepsNotes) or the repo is wired
    # (.trail/ up the tree). Superset: run if a .trail dir is found walking up from the project dir, or this checkout's
    # origin has a personal notes dir under ~/.trail/repos/<host>/<owner>/<repo>. Office worktrees of unwired repos skip.
    d=${CLAUDE_PROJECT_DIR:-}
    if [[ -z $d ]]; then c=${payload#*'"cwd":"'}; [[ $c != "$payload" ]] && d=${c%%'"'*}; fi
    [[ -n $d && -d $d ]] || run "$@"
    p=$d
    while [[ -n $p && $p != / && $p != "$HOME" ]]; do [[ -d $p/.trail ]] && run "$@"; p=${p%/*}; done
    u=$(git -C "$d" config --get remote.origin.url 2>/dev/null) || u=
    if [[ -n $u ]]; then
      u=${u%.git}; u=${u#*://}; u=${u#*@}; u=${u/://}
      [[ -d ${TRAIL_HOME:-$HOME/.trail}/repos/$u ]] && run "$@"
    fi
    exit 0 ;;
  *) run "$@" ;;
esac
