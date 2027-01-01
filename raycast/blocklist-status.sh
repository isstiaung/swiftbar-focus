#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Blocklist Status
# @raycast.mode inline
# @raycast.refreshTime 1m

# Optional parameters:
# @raycast.packageName Focus Blocklist
# @raycast.icon 🎯

# Documentation:
# @raycast.description Show whether the focus blocklist is on, off or on a timed break.

FOCUS=/Library/PrivilegedHelperTools/focus
[ -x "$FOCUS" ] || { echo "focus is not installed: run install.sh"; exit 1; }

state="$("$FOCUS" state 2>/dev/null)"
get() { printf '%s\n' "$state" | sed -n "s/^$1=//p"; }

if [ -n "$(get break_left)" ]; then echo "⏳ On a break, re-blocks in $(get break_left)"
elif [ "$(get on)" = 1 ]; then echo "🔒 ON, $(get domains) domains blocked"
elif [ "$(get on)" = 0 ]; then echo "🔓 OFF"
else echo "focus isn't working: re-run install.sh"; exit 1
fi
