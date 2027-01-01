# Contributing

Pull requests are welcome: fixes, support for more macOS versions, and features
that fit a small blocklist you toggle from the menu bar.

For anything bigger than a fix, open an issue first and say what you want to
change. It saves you building something that doesn't fit.

## Getting it running

[Setup](README.md#setup) in the README covers installing it. To run the tests,
which need no sudo and never touch your real setup:

```bash
./tests/run.sh
```

## What a pull request needs

- **The tests pass.** A change to the CLI, schedule, settings or menu comes with
  a test in `tests/run.sh`.
- **It was tried on a real Mac** if it touches `install.sh`, `uninstall.sh` or
  the background service. Say which macOS version.
- **Comments say why, not what.**

## Ground rules

- **Plain bash, and only tools that ship with macOS.** That means bash 3.2 and
  the BSD versions of `date`, `sed` and `awk`.
- **The CLI runs as root, so it trusts nothing the user can edit.** Settings are
  parsed, never sourced, and the sudoers rule stays as narrow as it is.
- **Nothing outside the focus markers in `/etc/hosts` is ever changed.**
- **No network calls, accounts or analytics.**

## Bugs

Include your macOS version and what `focus status` prints.

## Licence

By contributing, you agree your work is released under the
[MIT licence](LICENSE), like the rest of the project.
