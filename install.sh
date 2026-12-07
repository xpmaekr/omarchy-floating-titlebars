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
# Staging dir lives on the destination filesystem so each publish is a same-fs rename.
TMPDIR_PLUGIN=$(mktemp -d "$HYPR/.floating-titlebars.XXXXXX")
stage_block "$HYPR/hyprland.lua" "$tmp/hyprland.lua"
stage_block "$HYPR/bindings.lua" "$tmp/bindings.lua"

# Publish: refuse symlinked configs, back up originals, then move staged copies in.
# A failure at any point (backup or publish) runs the same rollback: restore
# every original from its backup, remove files this run created, and keep any
# backup that could not be restored.
shopt -s nullglob
staged_files=("$TMPDIR_PLUGIN"/*.new)
for staged in "${staged_files[@]}"; do
  dest="$HYPR/$(basename "${staged%.new}")"
  [[ -L "$dest" ]] || continue
  die "$dest is a symlink; refusing to replace it — manage the target file manually"
done

published=()
backups=()
rollback() {
  local i dest bak failed=0
  for i in "${!published[@]}"; do
    dest="${published[$i]}"
    bak="${backups[$i]}"
    if [[ -n "$bak" ]]; then
      # this run replaced an existing file: put the original back
      if mv -f "$bak" "$dest"; then
        :
      else
        echo "warning: could not restore $dest; recovery backup kept at $bak" >&2
        failed=1
      fi
    else
      # this run created the file: remove it
      rm -f "$dest" || { echo "warning: could not remove $dest (created by this run)" >&2; failed=1; }
    fi
  done
  published=()
  backups=()
  return "$failed"
}

publish() { # staged, dest
  local staged=$1 dest=$2 bak=""
  if [[ -f "$dest" ]]; then
    bak="$dest.bak.$$"
    if ! mv "$dest" "$bak"; then
      rollback || true
      die "cannot back up $dest; original files restored"
    fi
  fi
  # track the current file in the shared rollback before touching it further,
  # so a failure here restores it together with everything published earlier
  published+=("$dest")
  backups+=("$bak")
  if mv "$staged" "$dest"; then
    echo "written: $dest"
  else
    rollback || true
    die "failed to install $dest; original files restored"
  fi
}
for staged in "${staged_files[@]}"; do
  publish "$staged" "$HYPR/$(basename "${staged%.new}")"
done
for bak in "${backups[@]}"; do
  [[ -n "$bak" ]] && rm -f "$bak"
done
rm -rf "$tmp" "$TMPDIR_PLUGIN" 2>/dev/null || true

hyprctl reload >/dev/null
echo "done: ALT+H toggles titlebars on floating windows"
