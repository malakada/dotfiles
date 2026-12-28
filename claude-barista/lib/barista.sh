STATE_DIR=${BARISTA_STATE_DIR:-$HOME/.local/state/claude-barista}
SESSIONS_DIR=${BARISTA_SESSIONS_DIR:-$HOME/.claude/sessions}
CAFFEINATE=${BARISTA_CAFFEINATE:-caffeinate}
INTERVAL=${BARISTA_INTERVAL:-30}
IDLE_LIMIT=${BARISTA_IDLE_LIMIT:-300}
CAP=${BARISTA_CAP:-43200}
SHELL_LIMIT=${BARISTA_SHELL_LIMIT:-7200}

RECORD=$STATE_DIR/watcher
RELEASED=$STATE_DIR/released
SEEN=$STATE_DIR/seen
LOG=$STATE_DIR/barista.log
LOCK=$STATE_DIR/lock
SEP=$'\037'

now() { date +%s; }
clock() { date -r "$1" '+%a %H:%M'; }
log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$LOG"; }

proc_start() {
  TZ=UTC LC_ALL=C ps -p "$1" -o lstart= 2>/dev/null | tr -s ' ' | sed 's/ *$//'
}

same_proc() {
  [ -n "$1" ] && [ -n "$2" ] && [ "$(proc_start "$1")" = "$2" ]
}

is_claude() {
  case $(ps -p "$1" -o command= 2>/dev/null) in
    claude | "claude "* | */claude | */claude" "* | */claude/versions/* | *claude-code*) return 0 ;;
  esac
  return 1
}

lock() {
  mkdir -p "$STATE_DIR" || exit 1
  local tries=${1:-1}
  until shlock -f "$LOCK" -p $$; do
    tries=$((tries - 1))
    [ "$tries" -gt 0 ] || return 1
    sleep 0.2
  done
  trap 'rm -f "$LOCK"' EXIT
}

read_record() {
  w_pid="" w_start="" c_pid="" c_start="" since=""
  [ -f "$RECORD" ] || return 1
  IFS='|' read -r w_pid w_start c_pid c_start since <"$RECORD"
}

watcher_alive() {
  read_record && same_proc "$w_pid" "$w_start"
}

# Lines are kind<US>pid<US>procStart<US>status<US>minutes<US>name<US>cwd.
# ~/.claude/sessions is undocumented Claude Code internals; only *.json is read, never the *.key files.
snapshot() {
  local f pid fields status updated started name cwd waiting age kind actual
  if [ ! -d "$SESSIONS_DIR" ] || [ ! -r "$SESSIONS_DIR" ]; then
    echo "unreadable${SEP}sessions directory missing or unreadable"
    return
  fi
  for f in "$SESSIONS_DIR"/*.json; do
    [ -e "$f" ] || continue
    echo "files"
    pid=${f##*/}
    pid=${pid%.json}
    case $pid in '' | *[!0-9]*) continue ;; esac
    is_claude "$pid" || continue
    if ! fields=$(jq -er 'if (.status | type) == "string" then
          [.status, .statusUpdatedAt, .procStart, .name, .cwd, .waitingFor]
          | map(. // "" | tostring | gsub("[[:cntrl:]]"; " ")) | join("\u001f")
        else error("no status") end' "$f" 2>/dev/null); then
      echo "unreadable${SEP}cannot parse ${f##*/}"
      continue
    fi
    IFS=$SEP read -r status updated started name cwd waiting <<<"$fields"
    actual=$(proc_start "$pid")
    started=$(printf '%s' "$started" | tr -s ' ')
    [ -z "$started" ] || [ "$started" = "$actual" ] || continue
    updated=${updated%%.*}
    case $updated in '' | *[!0-9]*) age="" ;; *) age=$(($(now) - updated / 1000)) ;; esac
    case $status in
      busy) kind=working ;;
      shell) if [ -z "$age" ] || [ "$age" -lt "$SHELL_LIMIT" ]; then kind=working; else kind=idle; fi ;;
      idle) kind=idle ;;
      *wait* | *input* | *permission*) kind=waiting ;;
      *) kind=other ;;
    esac
    [ "$kind" = working ] || [ -z "$waiting" ] || kind=waiting
    [ -z "$age" ] || age=$((age / 60))
    printf '%s\n' "$kind$SEP$pid$SEP$actual$SEP$status$SEP$age$SEP${name:-pid $pid}$SEP$cwd"
  done
}

describe() {
  local name=$1 status=$2 age=$3 cwd=$4
  case $cwd in "$HOME"*) cwd="~${cwd#"$HOME"}" ;; esac
  printf '  %s [%s%s] %s\n' "$name" "$status" "${age:+ ${age}m}" "$cwd"
}

print_sessions() {
  local kind pid started status age name cwd count=0
  while IFS=$SEP read -r kind pid started status age name cwd; do
    case $kind in
      files | '') ;;
      unreadable) echo "  warning: $pid (staying awake to be safe)" ;;
      *)
        describe "$name" "$status" "$age" "$cwd"
        count=$((count + 1))
        ;;
    esac
  done <<<"$1"
  [ "$count" -gt 0 ] || echo "  no live Claude sessions found"
}
