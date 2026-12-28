#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd -P)
app=$HOME/.local/share/claude-barista
claude=$HOME/.claude
settings=$claude/settings.json
hook_command='"$HOME/.claude/hooks/guard-shared-processes"'
marker=/.claude/hooks/guard-shared-processes

links="bin/away:$HOME/.local/bin/away
bin/back:$HOME/.local/bin/back
hooks/guard-shared-processes:$claude/hooks/guard-shared-processes
rules/claude-barista.md:$claude/rules/claude-barista.md"

die() { echo "install.sh: $*" >&2; exit 1; }

ours() {
  [ -L "$1" ] || return 1
  case $(readlink "$1") in */claude-barista/"$2") return 0 ;; esac
  return 1
}

resolve_settings() {
  local link
  while [ -L "$settings" ]; do
    link=$(readlink "$settings")
    case $link in /*) settings=$link ;; *) settings=$(dirname "$settings")/$link ;; esac
  done
  [ ! -s "$settings" ] || jq -e 'type == "object"' "$settings" >/dev/null 2>&1 ||
    die "$settings is not a JSON object; fix it first"
}

has_entry() {
  [ -s "$settings" ] &&
    jq -e --arg m "$marker" 'any(.hooks.PreToolUse[]?.hooks[]?; .command // "" | contains($m))' "$settings" >/dev/null
}

rewrite_settings() {
  local tmp source=$settings
  mkdir -p "$claude" "$(dirname "$settings")"
  [ -s "$source" ] || source=""
  [ -z "$source" ] || cp -p "$source" "$claude/settings.json.backup-$(date +%Y%m%d%H%M%S)-$$"
  tmp=$(mktemp "$settings.XXXXXX")
  [ -z "$source" ] || cp -p "$source" "$tmp"
  if { [ -z "$source" ] && echo '{}' || cat "$source"; } | jq "$@" >"$tmp" && jq -e 'type == "object"' "$tmp" >/dev/null; then
    mv "$tmp" "$settings"
  else
    rm -f "$tmp"
    die "could not update $settings; left unchanged"
  fi
}

copy_app() {
  local staged
  mkdir -p "$(dirname "$app")"
  staged=$(mktemp -d "$app.XXXXXX")
  cp -R "$root/bin" "$root/lib" "$root/hooks" "$root/rules" "$staged/"
  chmod 755 "$staged"
  rm -rf "$app"
  mv "$staged" "$app"
}

install() {
  local src dest
  command -v jq >/dev/null || die "jq is required"
  resolve_settings
  while IFS=: read -r src dest; do
    [ ! -e "$dest" ] && [ ! -L "$dest" ] || ours "$dest" "$src" || die "$dest already exists and is not ours; move it first"
  done <<<"$links"

  [ ! -e "$app" ] || [ -f "$app/bin/away" ] || die "$app already exists and is not ours; move it first"

  copy_app
  while IFS=: read -r src dest; do
    mkdir -p "$(dirname "$dest")"
    ln -sfn "$app/$src" "$dest"
  done <<<"$links"

  has_entry || rewrite_settings --arg c "$hook_command" \
    '.hooks.PreToolUse += [{matcher: "Bash", hooks: [{type: "command", command: $c}]}]'

  echo "Installed."
  case :$PATH: in *:"$HOME/.local/bin":*) ;; *) echo "Note: add $HOME/.local/bin to your PATH." ;; esac
}

uninstall() {
  local src dest
  command -v jq >/dev/null || die "jq is required"
  resolve_settings
  ! has_entry || rewrite_settings --arg m "$marker" '
    def is_ours: .command // "" | contains($m);
    .hooks.PreToolUse |= map(
      if any(.hooks[]?; is_ours)
      then .hooks |= map(select(is_ours | not)) | select(.hooks | length > 0)
      else . end)
    | if .hooks.PreToolUse == [] then del(.hooks.PreToolUse) else . end
    | if .hooks == {} then del(.hooks) else . end'
  while IFS=: read -r src dest; do
    ! ours "$dest" "$src" || rm "$dest"
  done <<<"$links"
  [ ! -f "$app/bin/away" ] || rm -rf "$app"
  echo "Uninstalled."
}

case ${1:-} in
  '') install ;;
  --uninstall) uninstall ;;
  *) die "usage: install.sh [--uninstall]" ;;
esac
