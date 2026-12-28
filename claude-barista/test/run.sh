#!/bin/bash
root=$(cd "$(dirname "$0")/.." && pwd -P)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/barista-test.XXXXXX")
pids=$tmp/pids
: >"$pids"

export BARISTA_INTERVAL=0.2 BARISTA_IDLE_LIMIT=2 BARISTA_CAP=600 BARISTA_SHELL_LIMIT=7200

cat >"$tmp/caffeinate-stub" <<STUB
#!/bin/bash
echo \$\$ >>"$pids"
exec -a barista-stub sleep 60
STUB
chmod +x "$tmp/caffeinate-stub"

cleanup() {
  local state pid
  for state in "$tmp"/*/state; do
    [ -d "$state" ] && BARISTA_STATE_DIR=$state "$root/bin/back" >/dev/null 2>&1
  done
  while read -r pid; do
    case $(ps -p "$pid" -o command= 2>/dev/null) in
      "claude 60" | "barista-stub 60" | "other 60") kill "$pid" ;;
    esac
  done <"$pids"
  rm -rf "$tmp"
}
trap cleanup EXIT

setup() {
  dir=$tmp/$1
  mkdir -p "$dir/home" "$dir/sessions"
  export HOME=$dir/home BARISTA_STATE_DIR=$dir/state BARISTA_SESSIONS_DIR=$dir/sessions
  export BARISTA_CAFFEINATE=$tmp/caffeinate-stub
}

fail() { echo "FAIL [$group] $*"; failed=1; }
check() { local what=$1; shift; "$@" >/dev/null 2>&1 || fail "$what"; }
has() { case $2 in *"$1"*) ;; *) fail "expected '$1' in: $2" ;; esac; }
lacks() { case $2 in *"$1"*) fail "did not expect '$1' in: $2" ;; esac; }

fake_claude() {
  (exec -a claude sleep 60) >/dev/null 2>&1 &
  pid=$!
  echo "$pid" >>"$pids"
  sleep 0.1
}

session() {
  local pid=$1 status=$2 name=$3 ago=${4:-0}
  jq -n --argjson pid "$pid" --arg s "$status" --arg n "$name" \
    --arg p "$(TZ=UTC LC_ALL=C ps -p "$pid" -o lstart= | sed 's/ *$//')" \
    --argjson u "$((($(date +%s) - ago) * 1000))" \
    '{pid: $pid, status: $s, name: $n, statusUpdatedAt: $u, procStart: $p, cwd: "/tmp/x"}' \
    >"$BARISTA_SESSIONS_DIR/$pid.json"
}

wait_released() {
  local tries=80
  until [ -f "$BARISTA_STATE_DIR/released" ]; do
    tries=$((tries - 1))
    [ "$tries" -gt 0 ] || return 1
    sleep 0.1
  done
}

record_field() { cut -d'|' -f"$1" "$BARISTA_STATE_DIR/watcher"; }
alive() { kill -0 "$1" 2>/dev/null; }
dead() { local t=30; while alive "$1"; do t=$((t - 1)); [ $t -gt 0 ] || return 1; sleep 0.1; done; }

test_idle_release() {
  local a b w c out
  fake_claude; a=$pid
  fake_claude; b=$pid
  session "$a" busy alpha
  session "$b" waiting bravo
  echo secret >"$BARISTA_SESSIONS_DIR/$a.key"
  out=$("$root/bin/away")
  has alpha "$out"
  has "lid" "$out"
  lacks secret "$out"
  w=$(record_field 1); c=$(record_field 3)
  echo "$w" >>"$pids"
  [ "$(ps -p "$w" -o pgid= | tr -d ' ')" = "$w" ] || fail "watcher leads its own process group"
  sleep 3
  check "stays awake while busy" alive "$w"
  has "on since" "$("$root/bin/away" --status)"
  session "$a" idle alpha
  check "releases after idle" wait_released
  check "watcher exits" dead "$w"
  check "caffeinate exits" dead "$c"
  out=$("$root/bin/back")
  has "Already released" "$out"
  has "nothing was working" "$out"
  has "Finished while you were away" "$out"
  has alpha "$out"
  has "Waiting on you" "$out"
  has bravo "$out"
  has "was not on" "$("$root/bin/back")"
}

test_shell_cutoff() {
  local a
  fake_claude; a=$pid
  session "$a" shell recent 60
  "$root/bin/away" >/dev/null
  sleep 3
  check "recent shell holds" test ! -f "$BARISTA_STATE_DIR/released"
  session "$a" shell stale 8000
  check "old shell releases" wait_released
}

test_fail_awake_and_cap() {
  local a
  fake_claude; a=$pid
  echo '{broken' >"$BARISTA_SESSIONS_DIR/$a.json"
  BARISTA_CAP=5 "$root/bin/away" >/dev/null
  sleep 3
  check "unparseable holds" test ! -f "$BARISTA_STATE_DIR/released"
  check "cap releases" wait_released
  has "cap" "$(cat "$BARISTA_STATE_DIR/released")"
  has "cannot parse" "$(cat "$BARISTA_STATE_DIR/barista.log")"
}

test_missing_and_dead() {
  local a
  export BARISTA_SESSIONS_DIR=$dir/nowhere
  "$root/bin/away" >/dev/null
  sleep 3
  check "missing dir holds" test ! -f "$BARISTA_STATE_DIR/released"
  "$root/bin/back" >/dev/null
  export BARISTA_SESSIONS_DIR=$dir/sessions
  fake_claude; a=$pid
  session "$a" busy gone
  kill "$a"; wait "$a" 2>/dev/null
  "$root/bin/away" >/dev/null
  check "dead session ignored" wait_released
}

test_double_start() {
  local a out
  fake_claude; a=$pid
  session "$a" busy alpha
  "$root/bin/away" >"$dir/one" &
  local first=$!
  "$root/bin/away" >"$dir/two" &
  wait "$first" $!
  sleep 0.5
  out=$(cat "$dir/one" "$dir/two")
  [ "$(grep -c "Keeping the Mac awake" <<<"$out")" = 1 ] || fail "exactly one start: $out"
  [ "$(grep -c "watching" "$BARISTA_STATE_DIR/barista.log")" = 1 ] || fail "exactly one watcher"
  has "Already on" "$("$root/bin/away")"
  local w c
  w=$(record_field 1); c=$(record_field 3)
  out=$("$root/bin/back")
  has "Stopped" "$out"
  has "Still working" "$out"
  check "back stops watcher" dead "$w"
  check "back stops caffeinate" dead "$c"
}

test_reused_pid() {
  local other out
  (exec -a other sleep 60) >/dev/null 2>&1 &
  other=$!
  echo "$other" >>"$pids"
  mkdir -p "$BARISTA_STATE_DIR"
  echo "$other|Mon Jan 1 00:00:00 2001|$other|Mon Jan 1 00:00:00 2001|1000" >"$BARISTA_STATE_DIR/watcher"
  out=$("$root/bin/back")
  has "unexpectedly" "$out"
  check "reused pid untouched" alive "$other"
}

hook() {
  jq -n --arg c "$1" '{tool_input: {command: $c}}' | "$root/hooks/guard-shared-processes" 2>/dev/null
}

test_hook() {
  local cmd rc
  local blocked=(
    'caffeinate -i'
    'nohup caffeinate -dims &'
    'cd /x && caffeinate -t 3600 >/dev/null 2>&1 &'
    'FOO=1 /usr/bin/caffeinate -i make'
    'pkill caffeinate'
    'sudo killall caffeinate'
    'kill $(pgrep caffeinate)'
    'kill -9 `pgrep -f chromium`'
    'kill "$(pgrep -f playwright)"'
    'pkill -f "Google Chrome"'
    'killall chrome-headless-shell'
    'pkill -9 -f headless_shell'
    'ls; pkill -f chrome || true'
    'echo hi | pkill -f chromium'
    'x=$(pkill -f chrome)'
    $'echo one\npkill -f playwright'
    'ps aux | grep chrome | awk "{print \$2}" | xargs kill -9'
    'pgrep -f chromium | xargs kill'
    'playwright-cli close-all'
    'playwright-cli kill-all'
    'playwright-cli -s=foo close-all'
    'playwright-cli --session foo kill-all'
    'npx playwright-cli kill-all'
    'npx -y @playwright/cli@latest close-all'
    'env A=1 command playwright-cli close-all'
    'if true; then pkill -f chrome; fi'
    $'cat <<EOF\nhello\nEOF\npkill chrome'
  )
  local allowed=(
    'away'
    'back'
    'away --status'
    'kill 1234'
    'kill -9 1234 5678'
    'kill $(cat /tmp/chrome.pid)'
    'kill -0 $(pgrep chrome)'
    'playwright-cli -s=foo close'
    'npx playwright-cli -s=foo open https://example.com'
    'pgrep -fl caffeinate'
    'ps aux | grep -i chrome'
    'command -v caffeinate'
    'man caffeinate'
    'git commit -m "stop agents running pkill chrome; caffeinate is owned by away"'
    "echo 'playwright-cli close-all'"
    'echo pkill caffeinate'
    'grep -rn "kill-all\|pkill chrome" .'
    'rg "caffeinate -i; pkill chrome" docs'
    $'git commit -F - <<\'EOF\'\npkill chrome\ncaffeinate -i\nEOF'
    $'cat > notes.md <<-END\n\tplaywright-cli close-all\n\tEND'
    'ls # pkill chrome'
    'pkill -f "rails server"'
    "echo 'unterminated; pkill chrome"
    'npx playwright test'
    'grep -c chrome x > caffeinate.log'
    $'git commit -m "$(cat <<\'EOF\'\nDon\'t (ever) pkill chrome\n1) caffeinate -i\nEOF\n)"'
  )
  for cmd in "${blocked[@]}"; do
    hook "$cmd"; rc=$?
    [ $rc = 2 ] || fail "should block ($rc): $cmd"
  done
  for cmd in "${allowed[@]}"; do
    hook "$cmd"; rc=$?
    [ $rc = 0 ] || fail "should allow ($rc): $cmd"
  done
  echo 'not json caffeinate' | "$root/hooks/guard-shared-processes" || fail "bad JSON must exit 0"
  echo '{"tool_input":{"command":"caffeinate"}}' | PATH=/bin /bin/bash "$root/hooks/guard-shared-processes" || fail "no jq must exit 0"
}

test_install() {
  local copy=$dir/repo/claude-barista s=$HOME/.claude/settings.json real=$dir/dot/settings.json out before
  mkdir -p "$dir/repo" "$HOME/.claude" "$dir/dot"
  cp -R "$root" "$copy"
  cat >"$real" <<'JSON'
{"model":"x","hooks":{"PreToolUse":[{"hooks":[{"type":"command","command":"other"}]}],"Stop":[]}}
JSON
  ln -s "$real" "$s"
  before=$(jq -S . "$real")
  check "install" "$copy/install.sh"
  check "install twice" "$copy/install.sh"
  [ "$(jq '.hooks.PreToolUse | length' "$real")" = 2 ] || fail "one entry added once"
  [ "$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$real")" = other ] || fail "other hook kept"
  check "settings stays a symlink" test -L "$s"
  check "links resolve" test -x "$HOME/.local/bin/away"
  mv "$copy" "$copy.gone"
  has "off" "$("$HOME/.local/bin/away" --status)"
  has "was not on" "$("$HOME/.local/bin/back")"
  check "hook runs without the repo" "$HOME/.claude/hooks/guard-shared-processes" </dev/null
  mv "$copy.gone" "$copy"
  check "backup" ls "$HOME"/.claude/settings.json.backup-*
  check "uninstall" "$copy/install.sh" --uninstall
  check "uninstall twice" "$copy/install.sh" --uninstall
  [ "$(jq -S . "$real")" = "$before" ] || fail "settings restored"
  check "links removed" test ! -e "$HOME/.local/bin/away" -a ! -e "$HOME/.claude/rules/claude-barista.md"
  check "copy removed" test ! -e "$HOME/.local/share/claude-barista"

  rm "$s"
  check "install without settings" "$copy/install.sh"
  check "uninstall fresh" "$copy/install.sh" --uninstall
  [ "$(jq -c . "$s")" = "{}" ] || fail "fresh settings left empty"

  echo mine >"$HOME/.local/bin/back"
  out=$("$copy/install.sh" 2>&1) && fail "must not overwrite a file"
  has "already exists" "$out"
  [ "$(cat "$HOME/.local/bin/back")" = mine ] || fail "file preserved"
  check "nothing half-installed" test ! -e "$HOME/.local/bin/away"
  rm "$HOME/.local/bin/back"

  echo '{nope' >"$s"
  "$copy/install.sh" >/dev/null 2>&1 && fail "must reject invalid settings"
}

groups="idle_release shell_cutoff fail_awake_and_cap missing_and_dead double_start reused_pid hook install"
for group in $groups; do
  (
    failed=0
    setup "$group"
    "test_$group"
    exit $failed
  ) >"$tmp/$group.out" 2>&1 &
  eval "job_$group=$!"
done

status=0
for group in $groups; do
  eval "job=\$job_$group"
  if wait "$job"; then echo "ok   $group"; else status=1; echo "FAIL $group"; fi
  cat "$tmp/$group.out"
done

spawned=$(cat "$pids"; cut -d'|' -f1 "$tmp"/*/state/watcher 2>/dev/null)
cleanup
trap - EXIT
sleep 0.5
for pid in $spawned; do
  ! kill -0 "$pid" 2>/dev/null || { status=1; echo "FAIL leftover process $pid: $(ps -p "$pid" -o command=)"; }
done
leftover=$(ps -axo pid=,command= | grep -F "$tmp" | grep -v grep)
[ -z "$leftover" ] || { status=1; echo "FAIL leftover processes: $leftover"; }
exit $status
