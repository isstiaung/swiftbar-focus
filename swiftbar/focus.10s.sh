#!/bin/bash
#
# SwiftBar / xbar plugin for the `focus` blocklist toggle.
# Installed by install.sh. Keep the ".10s.sh" suffix (that's the refresh
# interval). Click-actions rely on the /etc/sudoers.d/focus NOPASSWD rule.
#
# <xbar.title>Focus</xbar.title>
# <xbar.desc>Toggle the /etc/hosts distraction blocklist</xbar.desc>
# <xbar.version>2.0</xbar.version>

FOCUS="/Library/PrivilegedHelperTools/focus"
SUDO="/usr/bin/sudo"

on=""; domains=""; break_left=""; breaks=""; countdown=""; schedule=""; service=""; hosts_ok=""; config_errors=""
while IFS='=' read -r key val; do
  case "$key" in
    on) on="$val" ;;
    domains) domains="$val" ;;
    break_left) break_left="$val" ;;
    breaks) breaks="$val" ;;
    countdown) countdown="$val" ;;
    schedule) schedule="$val" ;;
    service) service="$val" ;;
    hosts_ok) hosts_ok="$val" ;;
    config_errors) config_errors="$val" ;;
  esac
done < <("$FOCUS" state 2>/dev/null)

item() {  # label, then the focus arguments to run as root
  local label="$1" n=2 params="param1=-n param2=$FOCUS" a
  shift
  for a in "$@"; do n=$((n + 1)); params="$params param$n=$a"; done
  echo "$label | bash=$SUDO $params terminal=false refresh=true"
}

if [ -z "$on" ]; then
  echo "⚠️"
  echo "---"
  echo "focus isn't working: re-run install.sh | color=#c0392b"
  echo "Refresh | refresh=true"
  exit 0
fi

if [ -n "$break_left" ]; then
  if [ "$countdown" = yes ]; then echo "⏳ $break_left"; else echo "⏳"; fi
  echo "---"
  echo "On a break, re-blocks in $break_left | color=#c08a2d"
  echo "---"
  item "Re-block now" on
  item "Cancel timer, stay off" off
elif [ "$on" = 1 ]; then
  echo "🔒"
  echo "---"
  echo "ON, $domains domains blocked | size=12 color=gray"
  echo "---"
  item "Turn OFF" off
  for m in $breaks; do item "Break $m min" off "${m}m"; done
else
  echo "🔓"
  echo "---"
  echo "OFF | size=12 color=gray"
  echo "---"
  item "Turn ON" on
fi

echo "---"
echo "Schedule: ${schedule:-none} | size=12 color=gray"
[ "$service" = 1 ] || echo "⚠️ Background service not running: re-run install.sh | color=#c0392b"
[ "$hosts_ok" = 1 ] || echo "⚠️ The focus lines in /etc/hosts need fixing by hand: run focus status | color=#c0392b"
[ -z "$config_errors" ] || echo "⚠️ Settings $config_errors | color=#c0392b"
echo "Edit settings… | bash=$FOCUS param1=config terminal=true refresh=true"
echo "Edit blocklist… | bash=$FOCUS param1=edit terminal=true refresh=true"
echo "Refresh | refresh=true"
