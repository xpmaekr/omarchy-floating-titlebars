# omarchy-titlebars

ALT+H переключает заголовки (кнопки свернуть/развернуть/закрыть) на плавающих окнах Hyprland (hyprbars).

## Установка на другом ПК (Omarchy)

```bash
git clone <url-репо> && cd omarchy-titlebars
./install.sh
```

Скрипт кладёт `omarchy-toggle-floating-titlebars` в `~/.local/bin`, добавляет помеченные блоки в `~/.config/hypr/hyprland.lua` и `bindings.lua`, перезагружает Hyprland. Idempotent; `UPDATE=1 ./install.sh` обновляет блоки.

Удаление: убрать блоки `# BEGIN/END floating-titlebars` из обоих файлов и `rm ~/.local/bin/omarchy-toggle-floating-titlebars`.
