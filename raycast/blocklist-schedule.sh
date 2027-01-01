#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Blocklist Schedule
# @raycast.mode compact

# Optional parameters:
# @raycast.packageName Focus Blocklist
# @raycast.icon 🗓️
# @raycast.argument1 { "type": "text", "placeholder": "Mon-Fri 9-18, or none", "optional": true }

# Documentation:
# @raycast.description Change when blocking turns on by itself. Leave it blank to see the current schedule.

FOCUS=/Library/PrivilegedHelperTools/focus
[ -x "$FOCUS" ] || { echo "focus is not installed: run install.sh"; exit 1; }
"$FOCUS" help | grep -q 'focus schedule' || { echo "focus needs updating: run install.sh"; exit 1; }

# No sudo: the settings file is yours. The service picks up the change within 30 seconds.
if [ -n "${1:-}" ]; then out="$("$FOCUS" schedule "$1" 2>&1)"; else out="$("$FOCUS" schedule 2>&1)"; fi
code=$?
echo "${out#focus: }"
exit "$code"
