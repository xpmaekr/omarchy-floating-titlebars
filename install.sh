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

BEGIN_LUA="-- BEGIN floating-titlebars"; BEGIN="# BEGIN floating-titlebars"
END_LUA="-- END floating-titlebars"; END="# END floating-titlebars"

remove_block() { # file — delete one exact BEGIN..END marker pair, refuse anything else
  local file=$1
  local lua_begin="$BEGIN_LUA" lua_end="$END_LUA"
  local sh_begin="# BEGIN floating-titlebars" sh_end="$END"
  local pairs=("$lua_begin" "$lua_end" "$sh_begin" "$sh_end")
  local i found=0
  for ((i=0; i<${#pairs[@]}; i+=2)); do
    local b="${pairs[$i]}" e="${pairs[$((i+1))]}"
    n_begin=$(grep -cF -e "$b" "$file" || true)
    n_end=$(grep -cF -e "$e" "$file" || true)
    if [[ $n_begin -gt 0 || $n_end -gt 0 ]]; then
      if [[ $n_begin -ne 1 || $n_end -ne 1 ]]; then
        echo "error: $file has $n_begin '$b' / $n_end '$e' markers (need exactly one pair); fix manually" >&2
        exit 1
      fi
      found=1
      local start_line end_line
      start_line=$(grep -nF -e "$b" "$file" | cut -d: -f1)
      end_line=$(grep -nF -e "$e" "$file" | cut -d: -f1)
      if [[ $end_line -lt $start_line ]]; then
        echo "error: $file has END marker before BEGIN marker" >&2
        exit 1
      fi
      sed -i "${start_line},${end_line}d" "$file"
    fi
  done
  [[ $found -eq 1 ]] || { echo "error: $file contains 'floating-titlebars' but no valid marker pair; fix manually" >&2; exit 1; }
}

append_block() { # file, block-file
  local file=$1 block=$2
  if [[ -f "$file" ]] && grep -qF "floating-titlebars" "$file"; then
    if [[ "${UPDATE:-0}" == 1 ]]; then
      remove_block "$file"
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

append_block "$HYPR/hyprland.lua" "$tmp/hyprland.lua"
append_block "$HYPR/bindings.lua" "$tmp/bindings.lua"
rm -rf "$tmp"

hyprctl reload >/dev/null
echo "done: ALT+H toggles titlebars on floating windows"
