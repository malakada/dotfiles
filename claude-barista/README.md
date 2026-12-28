# claude-barista

One place to keep the Mac awake while Claude Code sessions finish, plus a guardrail that stops agents killing each other's browsers and `caffeinate`. Plain bash, no tokens spent. Needs macOS and `jq`.

## Install

```bash
./install.sh
```

It copies the scripts to `~/.local/share/claude-barista`, so nothing runs from this repo; re-run it after pulling changes. It links `away` and `back` into `~/.local/bin`, a PreToolUse hook into `~/.claude/hooks/` and a rules file into `~/.claude/rules/`, and adds one hook entry to `~/.claude/settings.json` (backed up first).

## Use

- `away` before stepping away. One detached watcher runs `caffeinate -i` and releases it after 5 minutes with no session working, or after 12 hours.
- `away --status` shows whether it is on and what each session is doing.
- `back` when you return. It stops the watcher and lists sessions that finished, are still working, or are waiting on you.

"Working" means `busy`, or `shell` (a background shell still running) for up to 2 hours. State and log are in `~/.local/state/claude-barista/`.

## Uninstall

```bash
back
./install.sh --uninstall
```

## Limits

- Closing the lid still sleeps the laptop.
- It reads `~/.claude/sessions/*.json`, which is undocumented Claude Code internals and may change. If those files can't be read, it stays awake until the 12 hour cap and logs why.
- The hook catches common commands, not every way to kill a process (`bash -c`, scripts and variables get through). It is a guardrail, not a security boundary.

## Test

```bash
./test/run.sh
```
