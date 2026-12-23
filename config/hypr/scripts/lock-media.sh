
#!/usr/bin/env bash

# ==========================================
# HYPRLOCK MEDIA V3
# ==========================================

export LC_NUMERIC=C

player=(playerctl --player=spotify)
cache="${XDG_CACHE_HOME:-$HOME/.cache}/hyprlock-media"

mkdir -p "$cache"

escape() {
    sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'
}

truncate() {
    local value="$1"
    local limit="$2"

    if (( ${#value} > limit )); then
        printf '%s…' "${value:0:limit-1}"
    else
        printf '%s' "$value"
    fi
}

case "$1" in

    # ALBUM COVER

    cover)
        url=$("${player[@]}" metadata mpris:artUrl 2>/dev/null)

        [ -z "$url" ] && exit 0

        key=$(printf '%s' "$url" | sha256sum | cut -d' ' -f1)
        file="$cache/$key.jpg"

        if [ ! -s "$file" ]; then
            tmp=$(mktemp "$cache/cover.XXXXXX")

            if curl -fsL --max-time 10 "$url" -o "$tmp"; then
                mv "$tmp" "$file"
            else
                rm -f "$tmp"
                exit 1
            fi
        fi

        printf '%s\n' "$file"
        ;;

    # METADATA

    title)
        title=$("${player[@]}" metadata title 2>/dev/null)
        truncate "$title" 34 | escape
        ;;

    artist)
        artist=$("${player[@]}" metadata artist 2>/dev/null)
        truncate "$artist" 36 | escape
        ;;

    # PLAYBACK CONTROLS

    play)
        "${player[@]}" play-pause
        ;;

    previous)
        "${player[@]}" previous
        ;;

    next)
        "${player[@]}" next
        ;;

    icon)
        status=$("${player[@]}" status 2>/dev/null)

        case "$status" in
            Playing) echo "" ;;
            Paused|Stopped) echo "" ;;
        esac
        ;;

    # PROGRESS BAR

    progress)
        pos=$("${player[@]}" position 2>/dev/null)
        len=$("${player[@]}" metadata mpris:length 2>/dev/null)

        LC_ALL=C awk -v p="$pos" -v l="$len" 'BEGIN {
            if (l <= 0) exit

            n = int(p * 1000000 / l * 28)

            if (n > 28) n = 28
            if (n < 0) n = 0

            printf "<span foreground=\"#cba6f7\">"

            for (i=0; i<n; i++)
                printf "━"

            printf "</span><span foreground=\"#585b70\">"

            for (i=n; i<28; i++)
                printf "━"

            printf "</span>"
        }'
        ;;

    # ELAPSED TIME

    elapsed)
        pos=$("${player[@]}" position 2>/dev/null)
        [ -z "$pos" ] && exit 0

        LC_ALL=C awk -v p="$pos" 'BEGIN {
            printf "%d:%02d", int(p/60), int(p)%60
        }'
        ;;

    # TOTAL DURATION

    duration)
        len=$("${player[@]}" metadata mpris:length 2>/dev/null)
        [ -z "$len" ] && exit 0

        LC_ALL=C awk -v l="$len" 'BEGIN {
            l = l / 1000000
            printf "%d:%02d", int(l/60), int(l)%60
        }'
        ;;

esac
