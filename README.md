# swiftbar-focus

A distraction blocker for macOS. It blocks a list of domains by writing them
into `/etc/hosts`, and puts a toggle in the menu bar through
[SwiftBar](https://github.com/swiftbar/SwiftBar). It can follow a schedule, and
timed breaks end by themselves.

https://github.com/user-attachments/assets/88496f67-c465-4abb-8f7d-0d4f8368ea6a

A 36-second video with no sound: a blocked site, turning the block on, a break
that counts down and ends by itself, the schedule, adding a site, and the
Raycast commands. The sites in it are sample data.

The menu bar icon shows the state:

- 🔒 blocking is on
- 🔓 blocking is off
- `⏳ 12m` on a timed break; blocking comes back in 12 minutes

## What's in here

| File | Installed to | What it is |
|---|---|---|
| `focus` | `/Library/PrivilegedHelperTools/focus`, linked from `/usr/local/bin/focus` | The CLI that edits `/etc/hosts` |
| `launchd/` | `/Library/LaunchDaemons` | Background service: runs the schedule and ends breaks |
| `swiftbar/focus.10s.sh` | your SwiftBar plugin folder | The menu bar item, refreshed every 10 seconds |
| `raycast/` | nowhere, Raycast reads it in place | Optional Raycast script commands |
| `blocklist.example` | `~/.config/focus/blocklist` | Starter list of domains |
| `config.example` | `~/.config/focus/config` | Starter settings |
| `install.sh` | — | Installs all of the above (except Raycast) plus the sudoers rule |
| `uninstall.sh` | — | Removes everything and unblocks |
| `tests/run.sh` | — | Tests; no sudo needed, never touches your real setup |

## Setup

You need a Mac and admin rights (`sudo`). It has been tried on macOS 27.3
and 26.7.3, on Apple silicon; other versions may work but are untested.

1. Install SwiftBar:

   ```sh
   brew install --cask swiftbar
   ```

2. Open SwiftBar once. It asks for a plugin folder; pick
   `~/.config/swiftbar/plugins` (create it if needed). If you already use
   SwiftBar with a different folder, keep it — the installer reads the
   setting.

3. Clone and install:

   ```sh
   git clone https://github.com/isstiaung/swiftbar-focus.git
   cd swiftbar-focus
   ./install.sh
   ```

   It asks for your password, to install the CLI, the background service and
   `/etc/sudoers.d/focus`.

4. In the SwiftBar menu choose **Refresh All**. A 🔓 appears in the menu bar.

5. Choose what to block with `focus edit`. Nothing is blocked until you turn it
   on, or set a schedule with `focus config`.

To update after changing anything in this repo, run `./install.sh` again. It
never overwrites your blocklist or settings.

## Settings

Run `focus config`, or pick **Edit settings…** in the menu bar. Changes apply
within 30 seconds, with no reinstall. The menu bar uses the terminal app chosen
in SwiftBar's own Preferences.

To change only the schedule, use `focus schedule Mon-Fri 9-18` or the **Blocklist
Schedule** command in Raycast.

| Setting | Default | What it does |
|---|---|---|
| `schedule` | none | When blocking turns on by itself, like `Mon-Fri 09:00-18:00`. Repeat the line for more windows |
| `schedule_end` | `off` | `off` unblocks when a window ends, `keep` stays blocked |
| `breaks` | `5 20 60` | Break lengths in the menu bar, in minutes |
| `default_break` | `20` | Raycast's break length when you leave it blank |
| `countdown` | `yes` | Show the minutes left next to the menu bar icon |

```
schedule = Mon-Fri 09:00-12:30
schedule = Mon,Wed 13:30-18:00
schedule = Sun-Thu 22:00-06:00    # runs past midnight
```

A mistake in the file is skipped, and shown in the menu bar and in
`focus status`.

How the schedule behaves:

- It acts only when a window starts or ends. If you turn blocking off by hand
  during a window, it stays off until the next window starts.
- If the Mac was asleep or off at that moment, it catches up afterwards.
- A break still running when a window ends is dropped, unless `schedule_end` is
  `keep`.

## Raycast (optional)

Five script commands for using focus from the keyboard. Run `./install.sh` first;
they use the same CLI and sudoers rule as the menu bar.

1. Open Raycast Settings (`⌘,`) → **Script Commands**. In older versions of
   Raycast, go to **Extensions** instead.
2. Click **＋** next to **Script Folders** (older versions: **＋** → **Add Script
   Directory**) and choose this repo's `raycast` folder.
3. Optionally give each command an alias or hotkey.

| Command | What it does |
|---|---|
| Blocklist On | Block everything in the blocklist |
| Blocklist Off | Unblock and cancel any pending re-block |
| Blocklist Break | Unblock for some minutes (`default_break` if left blank), then re-block |
| Blocklist Status | Shows the current state inline, refreshed every minute |
| Blocklist Schedule | Change the schedule: `Mon-Fri 9-18`, several with a comma between them, or `none`. Leave it blank to see the current one |

They are named "Blocklist" so they don't get mixed up with Raycast's own Focus
feature, which is separate and doesn't use this blocklist.

## Usage

From the menu bar: click the icon to turn blocking on or off, or take a
timed break.

From a terminal:

```sh
focus on            # block everything in the blocklist
focus off           # unblock
focus off 25m       # unblock for 25 minutes, then re-block (also 90s, 2h, or a bare number of minutes)
focus status        # show current state
focus list          # show the blocklist
focus add <domain>  # add domain(s); a bare domain also gets its www. variant
focus remove <d>    # remove domain(s)
focus edit          # open the blocklist in $EDITOR
focus schedule      # show the schedule; add one to set it, like Mon-Fri 9-18, or none
focus config        # open the settings in $EDITOR
```

In a terminal, `on` and `off` ask for your password. The menu bar and Raycast
never do.

## How it works

`focus on` writes one `0.0.0.0` and one `::` line per domain into
`/etc/hosts`, between two marker lines, then flushes the DNS cache. `focus off`
removes that block. Nothing outside the markers is touched. If a marker line is
missing, focus changes nothing and asks you to fix the file by hand.

There are two backups: `/etc/hosts.focus.orig` is your file from before focus was
installed and is never overwritten; `/etc/hosts.focus.bak` is from just before
the last change.

A small `launchd` service runs `focus tick` every 30 seconds. It re-blocks when
a break is over and follows the schedule. The break's end time is saved in
`/var/db/focus`, so breaks survive sleep and restarts. Changes the service makes
are logged to `/var/log/focus.log`.

The sudoers rule allows `focus on`, `focus off` and `focus off <duration>`
without a password, for your user only. That is what lets the menu bar work
without prompts. Anything extra on those commands is refused.

## Limits

- Pages that are already open can keep working until the browser drops its
  connection. Reload, or restart the browser.
- Subdomains are not covered automatically. List each host you want blocked
  (`reddit.com`, `www.reddit.com`, `old.reddit.com`, …).
- Anything that bypasses the system resolver, such as iCloud Private Relay in
  Safari or a VPN with its own DNS, can ignore `/etc/hosts`.
- A line you wrote in `/etc/hosts` yourself is yours: if it blocks a site,
  `focus off` won't unblock it.
- It is a speed bump, not a lock: you can always turn it off.

## Security note

`/Library/PrivilegedHelperTools/focus` runs as root without a password, so only root may be
able to replace it. That is why it isn't kept in `/usr/local/bin`, which often
belongs to your user when Homebrew is installed. The installer checks this.
Don't replace the file with a link into this repo.

The settings file and blocklist are yours to edit, so the CLI reads them with
your permissions, as plain values, and never runs anything in them.

Any program running as you can turn blocking on or off, and add sites to the
list. It can only block sites, not send them somewhere else.

To report a security problem, see [SECURITY.md](SECURITY.md).

## Uninstall

```sh
./uninstall.sh         # keeps your blocklist and settings
./uninstall.sh --all   # removes those too
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

[MIT](LICENSE)
