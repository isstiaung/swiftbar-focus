#!/bin/bash
# Install (or update) focus: blocklist, settings, CLI, background service,
# sudoers rule and SwiftBar plugin.
# Safe to re-run; your blocklist and settings are never overwritten.

set -euo pipefail
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"   # stock macOS tools only

[ "$(uname)" = "Darwin" ] || { echo "install: focus only supports macOS" >&2; exit 1; }
[ "$(id -u)" -ne 0 ] || { echo "install: run as your normal user, not with sudo" >&2; exit 1; }

HERE="$(cd "$(dirname "$0")" && pwd)"
HELPERS="/Library/PrivilegedHelperTools"
BIN="$HELPERS/focus"
LINK="/usr/local/bin/focus"
LABEL="io.github.isstiaung.focus"
PLIST="/Library/LaunchDaemons/$LABEL.plist"
SUDOERS="/etc/sudoers.d/focus"
CONF="$HOME/.config/focus"
PLUGINS="$(defaults read com.ameba.SwiftBar PluginDirectory 2>/dev/null || true)"
PLUGINS="${PLUGINS:-$HOME/.config/swiftbar/plugins}"

ORIGINAL="/etc/hosts.focus.orig"

# Never replace somebody else's command that happens to be called focus.
for f in "$BIN" "$LINK"; do
  if { [ -e "$f" ] || [ -L "$f" ]; } && [ "$(readlink "$f" || true)" != "$BIN" ] &&
     ! grep -q 'toggle a distraction blocklist in /etc/hosts' "$f" 2>/dev/null; then
    echo "install: $f already exists and isn't this focus. Move it away, then try again." >&2
    exit 1
  fi
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "==> blocklist and settings: $CONF (existing files are left alone)"
mkdir -p "$CONF"
[ -f "$CONF/blocklist" ] || cp "$HERE/blocklist.example" "$CONF/blocklist"
[ -f "$CONF/config" ] || cp "$HERE/config.example" "$CONF/config"
rm -f "$CONF/timer.pid"   # from older versions

# The CLI runs as root without a password, so it has to live where only root
# can replace it. /usr/local/bin often belongs to your user (Homebrew does
# that), so the real file goes in macOS's folder for root helpers and bin only
# gets a link.
echo "==> CLI: $BIN (needs sudo)"
[ -d "$HELPERS" ] || sudo install -d -o root -g wheel -m 1755 "$HELPERS"
for dir in /Library "$HELPERS"; do
  if [ "$(stat -f '%u' "$dir")" != 0 ] || [ -n "$(find "$dir" -maxdepth 0 -perm +022)" ]; then
    echo "install: $dir must be owned by root and writable only by root, or any program" >&2
    echo "could replace focus and run as root. Check it with: ls -ld $dir" >&2
    exit 1
  fi
done
# Your name and home directory are baked in, because neither is yours as root.
sed -e "s|@HOME@|$HOME|g" -e "s|@OWNER@|$(id -un)|g" "$HERE/focus" >"$tmp/focus"
sudo install -o root -g wheel -m 755 "$tmp/focus" "$BIN"
sudo mkdir -p "$(dirname "$LINK")"
sudo ln -sfn "$BIN" "$LINK"

if [ ! -e "$ORIGINAL" ]; then
  echo "==> keeping a copy of your hosts file: $ORIGINAL"
  sudo cp -p /etc/hosts "$ORIGINAL"
fi

# Lets the menu bar run exactly these focus commands as root without a
# password prompt. Validated with visudo before it is installed.
echo "==> sudoers rule: $SUDOERS"
{
  echo "# focus: passwordless on/off for the SwiftBar plugin and Raycast"
  printf '%s ALL=(root) NOPASSWD: %s on, %s off, %s off [0-9]*m, %s off [0-9]*h, %s off [0-9]*\n' \
    "$(id -un)" "$BIN" "$BIN" "$BIN" "$BIN" "$BIN"
} >"$tmp/sudoers"
visudo -cf "$tmp/sudoers" >/dev/null
sudo install -o root -g wheel -m 440 "$tmp/sudoers" "$SUDOERS"

echo "==> background service: $PLIST"
if launchctl print "system/$LABEL" >/dev/null 2>&1; then
  sudo launchctl bootout "system/$LABEL" 2>/dev/null || true
fi
sudo install -o root -g wheel -m 644 "$HERE/launchd/$LABEL.plist" "$PLIST"
for try in 1 2 3 4 5; do   # bootout finishes in the background, so retry
  if sudo launchctl bootstrap system "$PLIST" 2>"$tmp/err"; then break; fi
  [ "$try" -lt 5 ] || { cat "$tmp/err" >&2; echo "install: could not start the background service" >&2; exit 1; }
  sleep 1
done

echo "==> SwiftBar plugin: $PLUGINS/focus.10s.sh"
mkdir -p "$PLUGINS"
install -m 755 "$HERE/swiftbar/focus.10s.sh" "$PLUGINS/focus.10s.sh"

echo
echo "Done."
"$BIN" status
echo
echo "Change the schedule and break lengths with: focus config"
echo "If SwiftBar is not set up yet, see the README for the plugin folder step."
