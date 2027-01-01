#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Blocklist Break
# @raycast.mode silent

# Optional parameters:
# @raycast.packageName Focus Blocklist
# @raycast.icon ⏳
# @raycast.argument1 { "type": "text", "placeholder": "minutes (blank = default)", "optional": true }

# Documentation:
# @raycast.description Unblock for a number of minutes, then re-block automatically.

FOCUS=/Library/PrivilegedHelperTools/focus
[ -x "$FOCUS" ] || { echo "focus is not installed: run install.sh"; exit 1; }

mins="${1:-}"
# left blank: use default_break from the settings
[ -n "$mins" ] || mins="$("$FOCUS" state 2>/dev/null | sed -n 's/^default_break=//p')"
case "$mins" in
  ''|*[!0-9]*) echo "Minutes must be a whole number, got: $mins"; exit 1 ;;
esac
[ "$mins" -gt 0 ] || { echo "Minutes must be more than 0"; exit 1; }

# -n: never prompt. Relies on the /etc/sudoers.d/focus rule from install.sh.
/usr/bin/sudo -n "$FOCUS" off "${mins}m" 2>/dev/null || { echo "Could not start a break: re-run install.sh"; exit 1; }
