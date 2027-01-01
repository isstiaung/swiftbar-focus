#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Blocklist Off
# @raycast.mode silent

# Optional parameters:
# @raycast.packageName Focus Blocklist
# @raycast.icon 🔓

# Documentation:
# @raycast.description Unblock everything and cancel any pending re-block.

FOCUS=/Library/PrivilegedHelperTools/focus
[ -x "$FOCUS" ] || { echo "focus is not installed: run install.sh"; exit 1; }

# -n: never prompt. Relies on the /etc/sudoers.d/focus rule from install.sh.
/usr/bin/sudo -n "$FOCUS" off 2>/dev/null || { echo "Could not turn the blocklist off: re-run install.sh"; exit 1; }
