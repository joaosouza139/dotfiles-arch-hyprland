#!/usr/bin/env bash

cache="${XDG_CACHE_HOME:-$HOME/.cache}/mako-music"
mkdir -p "$cache"

last_track=""
last_status=""
notification_id=0

escape_markup() {
    printf '%s' "$1" | sed \
        -e 's/&/\&amp;/g' \
        -e 's/</\&lt;/g' \
        -e 's/>/\&gt;/g'
}

while true; do

    playerctl --player=spotify --follow metadata \
        --format '{{status}}|{{mpris:trackid}}|{{title}}' |
    while IFS='|' read -r status track_id title; do

        if [[ "$status" != "Playing" ]]; then
            last_status="$status"
            continue
        fi

        album=$(playerctl --player=spotify metadata album 2>/dev/null)
        artist=$(playerctl --player=spotify metadata artist 2>/dev/null)
        art_url=$(playerctl --player=spotify metadata mpris:artUrl 2>/dev/null)

        [[ -z "$title" ]] && continue

        if [[ "$track_id" == "$last_track" && "$last_status" == "Playing" ]]; then
            continue
        fi

        last_track="$track_id"
        last_status="$status"

        if [[ -z "$album" || "$album" == "$title" ]]; then
            album="Single"
        fi

        cover="$cache/$(printf '%s' "$art_url" | sha256sum | cut -d' ' -f1).jpg"
        icon="audio-x-generic"

        case "$art_url" in
            http://*|https://*)
                if [[ ! -s "$cover" ]]; then
                    curl -fsL --max-time 5 "$art_url" -o "$cover.tmp" &&
                        mv "$cover.tmp" "$cover"
                fi

                [[ -s "$cover" ]] && icon="$cover"
                ;;

            file://*)
                icon="${art_url#file://}"
                ;;

            /*)
                [[ -f "$art_url" ]] && icon="$art_url"
                ;;
        esac

        title=$(escape_markup "$title")
        album=$(escape_markup "$album")
        artist=$(escape_markup "$artist")

        body="<span foreground='#bac2de'>$album</span>
<span foreground='#a6adc8'>$artist</span>"

        notification_id=$(notify-send \
            --app-name="Music" \
            --icon="$icon" \
            --expire-time=5000 \
            --replace-id="$notification_id" \
            --print-id \
            "$title" \
            "$body")

    done

    sleep 2

done