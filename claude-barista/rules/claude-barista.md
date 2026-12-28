# Shared processes (claude-barista)

Many agents share this Mac. These rules override older notes telling agents to run `caffeinate`.

- Never start or kill `caffeinate`.
- When the user says they're stepping away, run `away`. When they're back, run `back` and relay its output.
- Always use your own named browser session (`playwright-cli -s=<name>`) and `close` only that one. Never `close-all` or `kill-all`.
- Only stop processes you started, by PID, never by name.
