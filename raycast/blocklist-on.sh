#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Blocklist On
# @raycast.mode silent

# Optional parameters:
# @raycast.packageName Focus Blocklist
# @raycast.icon 🔒

# Documentation:
# @raycast.description Block every domain in the focus blocklist.

FOCUS=/Library/PrivilegedHelperTools/focus
[ -x "$FOCUS" ] || { echo "focus is not installed: run install.sh"; exit 1; }

# -n: never prompt. Relies on the /etc/sudoers.d/focus rule from install.sh.
/usr/bin/sudo -n "$FOCUS" on 2>/dev/null || { echo "Could not turn the blocklist on: re-run install.sh"; exit 1; }
