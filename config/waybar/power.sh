
#!/usr/bin/env bash

choice=$(printf 'Cancel\nShutdown\n' | rofi \
    -dmenu \
    -i \
    -no-custom \
    -selected-row 0 \
    -p "Shutdown" \
    -mesg "Are you sure you want to shut down?" \
    -theme "$HOME/.config/rofi/power.rasi")

if [[ "$choice" == "Shutdown" ]]; then
    systemctl poweroff
fi
