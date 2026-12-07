#!/usr/bin/env bash
# Install floating-titlebars toggle on this machine.
# - script -> ~/.local/bin/omarchy-toggle-floating-titlebars
# - hyprbars on/off snippet -> end of ~/.config/hypr/hyprland.lua
# - ALT+H binding -> end of ~/.config/hypr/bindings.lua
# Idempotent: skips blocks already present. Re-run with UPDATE=1 to refresh files.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin/omarchy-toggle-floating-titlebars"
HYPR="$HOME/.config/hypr"
STATE="$HOME/.local/state/omarchy/floating-titlebars"

mkdir -p "$HOME/.local/bin" "$HYPR" "$(dirname "$STATE")"
[[ -f "$STATE" ]] || echo off > "$STATE"

install -m 755 "$DIR/scripts/toggle-titlebars" "$BIN"

# Managed marker pair (whole lines only). Both config files are validated and
# staged before any edit, so a failure leaves every original file untouched.
BEGIN_LUA="-- BEGIN floating-titlebars"
END_LUA="-- END floating-titlebars"
TMPDIR_PLUGIN=""

die() { echo "error: $*" >&2; [[ -n "$TMPDIR_PLUGIN" ]] && rm -rf "$TMPDIR_PLUGIN"; exit 1; }

stage_block_removal() { # file, staged — validate exactly one whole-line marker pair, stage stripped copy
  local file=$1 staged=$2 b e n_begin n_end begin_line end_line
  b=$BEGIN_LUA; e=$END_LUA
  n_begin=$(grep -cFx -e "$b" "$file" || true)
  n_end=$(grep -cFx -e "$e" "$file" || true)
  if [[ $n_begin -ne 1 || $n_end -ne 1 ]]; then
    die "$file has $n_begin '$b' / $n_end '$e' whole-line markers (need exactly one pair); fix manually"
  fi
  begin_line=$(grep -nFx -e "$b" "$file" | cut -d: -f1)
  end_line=$(grep -nFx -e "$e" "$file" | cut -d: -f1)
  if [[ $end_line -le $begin_line ]]; then
    die "$file has END marker at line $end_line, before BEGIN at line $begin_line"
  fi
  sed "${begin_line}d;${end_line}d" "$file" > "$staged"
}

append_block() { # file, block-file
  local file=$1 block=$2
  if [[ -f "$file" ]] && grep -qF "floating-titlebars" "$file"; then
    if [[ "${UPDATE:-0}" == 1 ]]; then
      staged="$TMPDIR_PLUGIN/$(basename "$file").new"
      stage_block_removal "$file" "$staged"
      cat "$block" >> "$staged"
      return
    else
      echo "skip: $file already has the block (UPDATE=1 to refresh)"
      return
    fi
  fi
  cat "$block" >> "$file"
  echo "added: $file"
}

tmp=$(mktemp -d)
cat > "$tmp/hyprland.lua" <<EOF
$BEGIN_LUA
do
  local state = io.open((os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/omarchy/floating-titlebars", "r")
  local on = state and state:read("*l") == "on"
  if state then state:close() end
  hl.config({
    plugin = {
      hyprbars = {
        enabled = on == true,
      },
    },
  })
end
$END_LUA
EOF

cat > "$tmp/bindings.lua" <<EOF
$BEGIN_LUA
o.bind("ALT + H", "Floating titlebars", "omarchy-toggle-floating-titlebars")
$END_LUA
EOF

# UPDATE=1: validate and stage BOTH files first, then swap — an invalid second
# file must not leave the first one modified.
if [[ "${UPDATE:-0}" == 1 ]]; then
  TMPDIR_PLUGIN=$(mktemp -d)
  append_block "$HYPR/hyprland.lua" "$tmp/hyprland.lua"
  append_block "$HYPR/bindings.lua" "$tmp/bindings.lua"
  for staged in "$TMPDIR_PLUGIN"/*.new; do
    [[ -e "$staged" ]] || break
    mv "$staged" "${HYPR}/$(basename "${staged%.new}")"
    echo "updated: $HYPR/$(basename "${staged%.new}")"
  done
else
  append_block "$HYPR/hyprland.lua" "$tmp/hyprland.lua"
  append_block "$HYPR/bindings.lua" "$tmp/bindings.lua"
fi
rm -rf "$tmp" "$TMPDIR_PLUGIN" 2>/dev/null || true

hyprctl reload >/dev/null
echo "done: ALT+H toggles titlebars on floating windows"
