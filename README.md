# Floating Titlebars

Toggle the titlebar (minimize / maximize / close buttons, `hyprbars`) on floating Hyprland windows. Ships as an Omarchy shell plugin plus a small CLI for an **ALT+H** keybinding. No bar widget — nothing appears in the bar.

**Before**

![Before: a floating Hyprland window with the titlebar shown](screenshots/before.png)

**After**

![After: the same floating window with the titlebar hidden](screenshots/after.png)

## What it does

- Toggles `plugin:hyprbars` on floating windows on/off.
- State is saved in `~/.local/state/omarchy/floating-titlebars` (`on` / `off`, default `off`) and survives reboots and shell restarts.
- Shows a desktop notification with the new state.

## Requirements

- [Omarchy](https://omarchy.org/) (Hyprland + Quickshell shell)
- `hyprctl`, `notify-send` (both ship with Omarchy)

No external dependencies beyond Omarchy itself.

## Install

### Plugin (recommended)

```bash
omarchy plugin add https://github.com/xpmaekr/omarchy-floating-titlebars
```

The shell service re-applies the saved state whenever the shell starts.

### Keybinding (ALT+H)

Run the installer once:

```bash
git clone https://github.com/xpmaekr/omarchy-floating-titlebars
cd omarchy-floating-titlebars
./install.sh
```

It copies the CLI to `~/.local/bin/omarchy-toggle-floating-titlebars`, adds a marked block to `~/.config/hypr/bindings.lua` (`ALT + H`) and to `~/.config/hypr/hyprland.lua` (applies the saved state at Hyprland start), then reloads Hyprland. Idempotent; `UPDATE=1 ./install.sh` refreshes the blocks.

## Remove

```bash
omarchy plugin remove io.github.xpmaekr.floating-titlebars
rm ~/.local/bin/omarchy-toggle-floating-titlebars
```

Then remove the `# BEGIN/END floating-titlebars` and `-- BEGIN/END floating-titlebars` blocks from `~/.config/hypr/bindings.lua` and `~/.config/hypr/hyprland.lua`.

## License

[MIT](LICENSE)
