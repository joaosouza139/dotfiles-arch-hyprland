#!/usr/bin/env bash

set -euo pipefail

WALLPAPER_DIR="$HOME/.config/hypr/wallpapers"
CACHE_DIR="$HOME/.cache/wallpaper-switcher"
THEME="$HOME/.config/rofi/wallpaper.rasi"
CONFIG="$HOME/.config/hypr/hyprpaper.conf"
CURRENT="$HOME/.config/hypr/current-wallpaper.jpg"

mkdir -p "$WALLPAPER_DIR" "$CACHE_DIR"

mapfile -d '' wallpapers < <(
    find "$WALLPAPER_DIR" -maxdepth 1 -type f \
        \( -iname '*.jpg' -o \
           -iname '*.jpeg' -o \
           -iname '*.png' -o \
           -iname '*.webp' \) \
        -print0 | sort -z
)

if (( ${#wallpapers[@]} == 0 )); then
    notify-send "Wallpapers" "No wallpapers found."
    exit 0
fi

generate_menu() {
    for wallpaper in "${wallpapers[@]}"; do
        filename="$(basename "$wallpaper")"
        name="${filename%.*}"

        hash="$(stat -c '%n:%Y:%s' "$wallpaper" |
            sha256sum | cut -d ' ' -f 1)"

        thumbnail="$CACHE_DIR/$hash.png"

        if [[ ! -f "$thumbnail" ]]; then
            magick "$wallpaper" \
                -auto-orient \
                -thumbnail '512x288^' \
                -gravity center \
                -extent 512x288 \
                "$thumbnail"
        fi

        printf '%s\0icon\x1f%s\n' \
            "$name" "$thumbnail"
    done
}

selected="$(
    generate_menu | rofi \
        -dmenu \
        -i \
        -show-icons \
        -format i \
        -p "Wallpapers" \
        -theme "$THEME"
)" || exit 0

[[ "$selected" =~ ^[0-9]+$ ]] || exit 0

wallpaper="${wallpapers[$selected]}"

# Save a persistent copy for Hyprpaper and Hyprlock.
magick "$wallpaper" \
    -auto-orient \
    -quality 95 \
    "$CURRENT.tmp.jpg"

mv -f "$CURRENT.tmp.jpg" "$CURRENT"

# Preserve the original config on first use.
if [[ -f "$CONFIG" && ! -f "$CONFIG.bak" ]]; then
    cp "$CONFIG" "$CONFIG.bak"
fi

# Persist wallpaper across reboots.
cat > "$CONFIG" <<EOF
wallpaper {
    monitor =
    path = $CURRENT
    fit_mode = cover
}

splash = false
ipc = true
EOF

# Apply wallpaper to connected monitors.
while IFS= read -r monitor; do
    hyprctl hyprpaper wallpaper \
        "$monitor,$CURRENT,cover"
done < <(hyprctl monitors -j | jq -r '.[].name')

notify-send -a "Wallpapers" \
    "Wallpaper applied" \
    "$(basename "$wallpaper")" \
    -i "$CURRENT"
