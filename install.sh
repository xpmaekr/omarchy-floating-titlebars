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
BEGIN_LUA="-- BEGIN floating-titlebars"
END="# END floating-titlebars"
END_LUA="-- END floating-titlebars"

append_block() { # file, block-file
  local file=$1 block=$2
  if [[ -f "$file" ]] && grep -qF "floating-titlebars" "$file"; then
    if [[ "${UPDATE:-0}" == 1 ]]; then
      sed -i "/floating-titlebars\$/,/^# END floating-titlebars$/d;/floating-titlebars\$/,/^-- END floating-titlebars$/d" "$file"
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
