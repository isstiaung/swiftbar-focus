#!/bin/bash
# Tests for the focus CLI. Uses a fake hosts file, a fake clock and stubbed
# system commands, so it needs no sudo and never touches the real setup.

set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

mkdir "$T/bin"
printf '#!/bin/bash\n[ "$1" = -n ] && shift\nexec "$@"\n' >"$T/bin/sudo"
printf '#!/bin/bash\nexit 0\n' | tee "$T/bin/dscacheutil" "$T/bin/killall" >/dev/null
printf '#!/bin/bash\n[ ! -e "%s/no-service" ]\n' "$T" >"$T/bin/launchctl"
chmod 755 "$T"/bin/*
export PATH="$T/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export FOCUS_HOSTS="$T/hosts" FOCUS_STATE="$T/state" FOCUS_CONFIG="$T/config" FOCUS_BLOCKLIST="$T/blocklist"

fails=0; n=0
check() {  # name, expected, actual
  n=$((n + 1))
  if [ "$2" = "$3" ]; then echo "ok   $1"
  else fails=$((fails + 1)); echo "FAIL $1"; echo "     expected: $2"; echo "     actual:   $3"; fi
}
reset() {  # $1 = settings
  rm -rf "$T/state" "$T/no-service"
  printf '127.0.0.1 localhost\n10.0.0.5 my-server\n' >"$T/hosts"
  printf '# sites\nreddit.com\nx.com\n' >"$T/blocklist"
  printf '%s\n' "$1" >"$T/config"
}
at() { export FOCUS_NOW="$(date -j -f '%Y-%m-%d %H:%M:%S' "$1:00" +%s)"; }  # 2027-01-04 is a Monday
focus() { /bin/bash "$HERE/focus" "$@"; }
get() { focus state | sed -n "s/^$1=//p"; }
ticks() { at "$1"; focus tick >/dev/null; get on; }

WORK="schedule = Mon-Fri 09:00-18:00"

echo "# hosts file"
reset ""; at "2027-01-04 10:00"; cp "$T/hosts" "$T/orig"
focus on >/dev/null
check "on blocks" 1 "$(get on)"
check "on writes v4 and v6 lines" 4 "$(grep -cE '^(0\.0\.0\.0|::) (reddit|x)\.com$' "$T/hosts")"
focus on >/dev/null
check "on twice doesn't duplicate" 4 "$(grep -cE '^(0\.0\.0\.0|::) ' "$T/hosts")"
focus off >/dev/null
check "off restores the file exactly" "" "$(diff "$T/orig" "$T/hosts")"
: >"$T/blocklist"; focus on >/dev/null; focus off >/dev/null
check "empty blocklist keeps other entries" "" "$(diff "$T/orig" "$T/hosts")"
reset ""; printf '127.0.0.1 x.com myapp.local\n' >>"$T/hosts"; cp "$T/hosts" "$T/shared"
focus on >/dev/null; focus off >/dev/null
check "hand-written lines that name a blocked site are kept" "" "$(diff "$T/shared" "$T/hosts")"
reset ""; printf 'localhost\nLocalHost\nbroadcasthost\nip6-localhost\nreddit.com\n' >"$T/blocklist"
check "names the Mac relies on are never blocked" "reddit.com" "$(focus list)"
focus add localhost >/dev/null 2>&1; check "add refuses localhost" 1 "$?"
focus add https://x.com/home >/dev/null 2>&1; check "add refuses a web address" 1 "$?"
printf 'reddit.com' >"$T/blocklist"; focus add foo.com >/dev/null
check "add after an unfinished last line" "reddit.com foo.com www.foo.com" "$(focus list | paste -sd' ' -)"
for broken in "drop the end" "drop the start" "two blocks"; do
  reset ""; focus on >/dev/null
  case "$broken" in
    "drop the end") grep -v '^# <<<' "$T/hosts" >"$T/h" ;;
    "drop the start") grep -v '^# >>>' "$T/hosts" >"$T/h" ;;
    "two blocks") cat "$T/hosts" "$T/hosts" >"$T/h" ;;
  esac
  echo '10.0.0.9 after-block' >>"$T/h"; cp "$T/h" "$T/hosts"
  for c in on off "off 20m"; do
    focus $c >/dev/null 2>&1
    check "damaged markers ($broken): '$c' refuses, file untouched" "1 " "$? $(diff "$T/h" "$T/hosts")"
  done
  check "damaged markers ($broken): reported" 0 "$(get hosts_ok)"
done
echo "$((FOCUS_NOW - 5))" >"$T/due"; mkdir -p "$T/state"; cp "$T/due" "$T/state/break_until"
check "damaged markers: service logs it once and waits" "1 0 " "$(focus tick | wc -l | tr -d ' ') $(focus tick | wc -l | tr -d ' ') $(diff "$T/h" "$T/hosts")"
reset ""; rm "$T/blocklist"; focus on >/dev/null 2>&1
check "missing blocklist changes nothing" "1 " "$? $(diff "$T/orig" "$T/hosts")"
reset ""
for c in "on now" "off 5 more" "status x" "tick x" "list x"; do
  focus $c >/dev/null 2>&1; check "extra arguments refused: '$c'" "1 0" "$? $(get on)"
done
printf 'reddit.com\nbad|host\n$(id)\n' >"$T/blocklist"
check "non-hostnames are ignored" "reddit.com" "$(focus list)"

echo "# breaks"
reset ""; at "2027-01-04 10:00"; focus on >/dev/null
focus off 20m >/dev/null
check "break unblocks" "0 20m" "$(get on) $(get break_left)"
at "2027-01-04 10:08"; check "countdown" "12m" "$(get break_left)"
check "mid-break tick stays off" 0 "$(ticks "2027-01-04 10:19")"
check "break over re-blocks" 1 "$(ticks "2027-01-04 10:20")"
check "break is cleared" "" "$(get break_left)"
focus off 20m >/dev/null
check "break that ended while shut down re-blocks" 1 "$(ticks "2027-01-05 08:00")"
focus off 20m >/dev/null; focus off >/dev/null
check "off cancels the break" 0 "$(ticks "2027-01-05 09:00")"
focus on >/dev/null; focus off 20m >/dev/null; focus on >/dev/null
check "on cancels the break" "1 " "$(get on) $(get break_left)"
focus off 08m >/dev/null; check "leading zero" "8m" "$(get break_left)"
focus off 2h >/dev/null; check "hours" "2h 00m" "$(get break_left)"
focus on >/dev/null
for bad in abc 0 -5 1.5 5x; do
  focus off "$bad" >/dev/null 2>&1
  check "bad duration '$bad' fails and stays on" "1 1" "$? $(get on)"
done
touch "$T/no-service"; focus off 20m >/dev/null 2>&1
check "no break without the service" "1 1" "$? $(get on)"

echo "# schedule"
reset "$WORK"
check "before the window" 0 "$(ticks "2027-01-04 08:59")"
check "window starts" 1 "$(ticks "2027-01-04 09:00")"
focus off >/dev/null
check "manual off holds inside the window" 0 "$(ticks "2027-01-04 12:00")"
check "window ends" 0 "$(ticks "2027-01-04 18:00")"
check "on again next day" 1 "$(ticks "2027-01-05 09:00")"
focus off >/dev/null
check "asleep overnight, into the next window" 1 "$(ticks "2027-01-06 11:00")"
check "asleep past the end" 0 "$(ticks "2027-01-06 21:00")"
focus on >/dev/null
check "manual on holds outside the window" 1 "$(ticks "2027-01-06 22:00")"
focus off >/dev/null
check "not on Saturday" 0 "$(ticks "2027-01-09 10:00")"

reset "$WORK"; at "2027-01-04 20:00"; focus on >/dev/null
check "first run outside a window leaves it alone" 1 "$(ticks "2027-01-04 20:01")"
reset "$WORK"
check "first run inside a window blocks" 1 "$(ticks "2027-01-04 10:00")"
at "2027-01-04 17:50"; focus off 20m >/dev/null
check "break running at the end is dropped" 0 "$(ticks "2027-01-04 18:00")"
check "and doesn't re-block later" 0 "$(ticks "2027-01-04 18:15")"
at "2027-01-05 08:55"; focus off 20m >/dev/null
check "break running at the start is kept" 0 "$(ticks "2027-01-05 09:00")"
check "then re-blocks" 1 "$(ticks "2027-01-05 09:15")"
echo "" >"$T/config"
check "removing the schedule changes nothing" 1 "$(ticks "2027-01-05 20:00")"

reset "$WORK"$'\n'"schedule_end = keep"
ticks "2027-01-04 10:00" >/dev/null
check "schedule_end = keep" 1 "$(ticks "2027-01-04 18:00")"
reset "schedule = Mon-Fri 9-12:30"$'\n'"schedule = Mon,Wed 13:30-18:00"
check "two windows: first" 1 "$(ticks "2027-01-04 12:29")"
check "two windows: gap" 0 "$(ticks "2027-01-04 12:30")"
check "two windows: second" 1 "$(ticks "2027-01-04 13:30")"
ticks "2027-01-05 12:45" >/dev/null
check "two windows: second not on Tuesday" 0 "$(ticks "2027-01-05 14:00")"
reset "schedule = Sun-Thu 22:00-06:00"
check "overnight: Sunday night" 1 "$(ticks "2027-01-03 23:00")"
focus off >/dev/null
check "overnight: same window after midnight" 0 "$(ticks "2027-01-04 01:00")"
check "overnight: ends" 0 "$(ticks "2027-01-04 06:00")"
check "overnight: Friday morning" 1 "$(ticks "2027-01-08 05:00")"
ticks "2027-01-08 07:00" >/dev/null
check "overnight: not Friday night" 0 "$(ticks "2027-01-08 23:00")"
reset "schedule = Daily 00:00-24:00"
check "all day, every day" 1 "$(ticks "2027-01-10 23:59")"

echo "# settings"
reset ""; rm "$T/config"
check "defaults without a settings file" "5 20 60/20/yes//" "$(get breaks)/$(get default_break)/$(get countdown)/$(get schedule)/$(get config_errors)"
cp "$HERE/config.example" "$T/config"
check "example settings are valid, with no schedule" "/" "$(get schedule)/$(get config_errors)"
reset "  breaks=10   45 # mine"$'\n'"default_break = 45"$'\n'"countdown = no"
check "custom values" "10 45/45/no/" "$(get breaks)/$(get default_break)/$(get countdown)/$(get config_errors)"
sed 's/^# schedule = /schedule = /' "$HERE/config.example" >"$T/config"
check "example schedule works once uncommented" "Mon-Fri 09:00-18:00/" "$(get schedule)/$(get config_errors)"
for bad in "schedule = Mon-Fri" "schedule = Foo 9-18" "schedule = Mon 9-25" "schedule = Mon 9:5-18" "schedule = Mon 09:00-09:00" \
           "schedule = Mon * 9-18" "breaks = 5 x" "breaks =" "default_break = 0" "countdown = maybe" "schedule_end = on" "nope = 1" "hello"; do
  reset "$bad"
  check "rejects '$bad'" "line 1" "$(get config_errors | cut -d: -f1)"
done
reset 'breaks = $(touch '"$T"'/pwned)'; focus tick
check "settings are never executed" no "$([ -e "$T/pwned" ] && echo yes || echo no)"

echo "# focus schedule"
sched() { focus schedule "$@" 2>&1; }
reset "$WORK"$'\n'"# my note"$'\n'"breaks = 10"
check "shows the schedule" "focus: schedule Mon-Fri 09:00-18:00" "$(sched)"
check "changes it and says what it was" "focus: schedule is now Mon-Thu 10-17 (was Mon-Fri 09:00-18:00)" "$(sched Mon-Thu 10-17)"
check "leaves the other lines alone" "schedule = Mon-Thu 10-17|# my note|breaks = 10" "$(paste -sd'|' - <"$T/config")"
sched "Mon-Fri 9-12:30, Mon, Wed 13:30-18:00" >/dev/null
check "several windows" "schedule = Mon-Fri 9-12:30|schedule = Mon,Wed 13:30-18:00|# my note|breaks = 10" "$(paste -sd'|' - <"$T/config")"
sched "$(get schedule)" >/dev/null
check "takes back what it shows" "Mon-Fri 9-12:30, Mon,Wed 13:30-18:00" "$(get schedule)"
cp "$T/config" "$T/before"
for bad in "Mon-Fri" "9-18" "Foo 9-18" "Mon 9-25" "Mon 9-18 Tue" "Mon * 9-18" "off" "Mon 9-18 # x" '$(id) 9-18' "Mon 9-18, Tue 9-99"; do
  sched "$bad" >/dev/null; check "refuses '$bad', settings untouched" "1 " "$? $(diff "$T/before" "$T/config")"
done
check "none removes it" "focus: schedule is now none (was Mon-Fri 9-12:30, Mon,Wed 13:30-18:00)" "$(sched none)"
check "none leaves the other lines alone" "# my note|breaks = 10" "$(paste -sd'|' - <"$T/config")"
check "shows that there is none" "focus: schedule none" "$(sched)"
cp "$HERE/config.example" "$T/config"; sched Daily 9-18 >/dev/null
check "goes under the example" "# schedule = Mon-Fri 09:00-18:00|schedule = Daily 9-18" "$(grep 'schedule = ' "$T/config" | paste -sd'|' -)"
check "adds one line to the example settings" "1" "$(diff "$HERE/config.example" "$T/config" | grep -c '^[<>]')"
rm "$T/config"; sched Mon 9-18 >/dev/null
check "works without a settings file" "schedule = Mon 9-18" "$(cat "$T/config")"
mv "$T/config" "$T/linked"; ln -s "$T/linked" "$T/config"; sched Tue 9-18 >/dev/null
check "a linked settings file stays linked" "yes schedule = Tue 9-18" "$([ -L "$T/config" ] && echo yes) $(cat "$T/linked")"
rm "$T/config"
reset "$WORK"; ticks "2027-01-04 17:30" >/dev/null; sched Mon-Fri 9-17 >/dev/null
check "the service follows the new hours" 0 "$(ticks "2027-01-04 17:31")"

echo "# menu bar and Raycast"
sed "s|/Library/PrivilegedHelperTools/focus|$T/focus|; s|/usr/bin/sudo|$T/bin/sudo|" "$HERE/swiftbar/focus.10s.sh" >"$T/plugin"
printf '#!/bin/bash\nexec /bin/bash "%s/focus" "$@"\n' "$HERE" >"$T/focus"; chmod 755 "$T/focus"
plugin() { /bin/bash "$T/plugin"; }
ray() { sed "s|/Library/PrivilegedHelperTools/focus|$T/focus|; s|/usr/bin/sudo|$T/bin/sudo|" "$HERE/raycast/blocklist-$1.sh" >"$T/ray"; shift; /bin/bash "$T/ray" "$@"; }
reset "breaks = 10 45"$'\n'"default_break = 45"$'\n'"$WORK"; at "2027-01-04 10:00"
check "icon off" "🔓" "$(plugin | head -1)"
ray on >/dev/null
check "icon on" "🔒" "$(plugin | head -1)"
check "menu uses your break lengths" "Break 10 min,Break 45 min" "$(plugin | grep -o 'Break [0-9]* min' | paste -sd, -)"
check "menu action" "1" "$(plugin | grep -c "param1=-n param2=$T/focus param3=off param4=45m terminal=false")"
check "menu shows the schedule" 1 "$(plugin | grep -c 'Schedule: Mon-Fri 09:00-18:00')"
ray break >/dev/null
check "Raycast break uses default_break" "45m" "$(get break_left)"
check "icon countdown" "⏳ 45m" "$(plugin | head -1)"
check "Raycast status" "⏳ On a break, re-blocks in 45m" "$(ray status)"
ray break 7 >/dev/null; check "Raycast break with minutes" "7m" "$(get break_left)"
echo "countdown = no" >>"$T/config"; check "countdown hidden" "⏳" "$(plugin | head -1)"
check "Raycast schedule, left blank" "schedule Mon-Fri 09:00-18:00" "$(ray schedule "")"
check "Raycast schedule" "schedule is now Mon-Fri 8-16 (was Mon-Fri 09:00-18:00)" "$(ray schedule "Mon-Fri 8-16")"
ray schedule "whenever" >/dev/null; check "Raycast schedule reports a mistake" "1 Mon-Fri 8-16" "$? $(get schedule)"
ray off >/dev/null; check "Raycast off" "🔓 OFF" "$(ray status)"
echo "oops" >>"$T/config"; check "menu shows settings problems" 1 "$(plugin | grep -c '⚠️ Settings line 5')"
rm "$T/focus"; check "menu says when focus is missing" "⚠️" "$(plugin | head -1)"

echo
echo "$((n - fails)) of $n passed"
[ "$fails" -eq 0 ]
