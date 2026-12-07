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

stage_block() { # file, block-file — stage the final content; nothing is written until both files pass
  local file=$1 block=$2
  local staged="$TMPDIR_PLUGIN/$(basename "$file").new"
  local n_begin n_end begin_line end_line
  if [[ -f "$file" ]] && grep -qF "floating-titlebars" "$file"; then
    if [[ "${UPDATE:-0}" != 1 ]]; then
      echo "skip: $file already has the block (UPDATE=1 to refresh)"
      return
    fi
    n_begin=$(grep -cFx -e "$BEGIN_LUA" "$file" || true)
    n_end=$(grep -cFx -e "$END_LUA" "$file" || true)
    [[ $n_begin -eq 1 && $n_end -eq 1 ]] || \
      die "$file has $n_begin '$BEGIN_LUA' / $n_end '$END_LUA' whole-line markers (need exactly one pair); fix manually"
    begin_line=$(grep -nFx -e "$BEGIN_LUA" "$file" | cut -d: -f1)
    end_line=$(grep -nFx -e "$END_LUA" "$file" | cut -d: -f1)
    [[ $end_line -gt $begin_line ]] || \
      die "$file has END marker at line $end_line, before BEGIN at line $begin_line"
    # remove the ENTIRE old block (markers and body), not just the marker lines
    sed "${begin_line},${end_line}d" "$file" > "$staged"
  else
    if [[ -f "$file" ]]; then cp "$file" "$staged"; else : > "$staged"; fi
  fi
  cat "$block" >> "$staged"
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

# Both files are validated and staged first; only then are originals replaced —
# an error in the second file leaves the first untouched.
TMPDIR_PLUGIN=$(mktemp -d)
stage_block "$HYPR/hyprland.lua" "$tmp/hyprland.lua"
stage_block "$HYPR/bindings.lua" "$tmp/bindings.lua"
for staged in "$TMPDIR_PLUGIN"/*.new; do
  [[ -e "$staged" ]] || break
  mv "$staged" "$HYPR/$(basename "${staged%.new}")"
  echo "written: $HYPR/$(basename "${staged%.new}")"
done
rm -rf "$tmp" "$TMPDIR_PLUGIN" 2>/dev/null || true

hyprctl reload >/dev/null
echo "done: ALT+H toggles titlebars on floating windows"
