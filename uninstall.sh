#!/bin/bash
# Remove focus and unblock everything. Your blocklist and settings are kept
# unless you pass --all.

set -euo pipefail
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"   # stock macOS tools only

[ "$(id -u)" -ne 0 ] || { echo "uninstall: run as your normal user, not with sudo" >&2; exit 1; }
case "${1:-}" in ''|--all) ;; *) echo "usage: ./uninstall.sh [--all]" >&2; exit 1 ;; esac

BIN="/Library/PrivilegedHelperTools/focus"
LINK="/usr/local/bin/focus"
LABEL="io.github.isstiaung.focus"
CONF="$HOME/.config/focus"
PLUGINS="$(defaults read com.ameba.SwiftBar PluginDirectory 2>/dev/null || true)"
PLUGINS="${PLUGINS:-$HOME/.config/swiftbar/plugins}"

# The service goes first, so it can't turn blocking back on halfway through.
echo "==> background service (needs sudo)"
if launchctl print "system/$LABEL" >/dev/null 2>&1; then sudo launchctl bootout "system/$LABEL"; fi
sudo rm -f "/Library/LaunchDaemons/$LABEL.plist"

echo "==> unblocking"
if [ -x "$BIN" ]; then sudo "$BIN" off; fi

echo "==> CLI, sudoers rule and saved state"
if [ "$(readlink "$LINK" || true)" = "$BIN" ]; then sudo rm -f "$LINK"; fi
sudo rm -f "$BIN" /etc/sudoers.d/focus /var/log/focus.log /etc/hosts.focus.bak /etc/hosts.focus.tmp
sudo rm -rf /var/db/focus

echo "==> SwiftBar plugin"
rm -f "$PLUGINS/focus.10s.sh"

if [ "${1:-}" = --all ]; then
  echo "==> blocklist and settings"
  rm -f "$CONF/blocklist" "$CONF/config"
  rmdir "$CONF" 2>/dev/null || true
fi

echo
echo "Done. Left in place:"
[ ! -d "$CONF" ] || echo "  $CONF (your blocklist and settings)"
[ ! -e /etc/hosts.focus.orig ] || echo "  /etc/hosts.focus.orig (your hosts file from before focus was installed)"
echo "If you added the scripts to Raycast, remove the folder in its settings."
