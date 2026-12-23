
#!/usr/bin/env bash

socket="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"

notification_id=0
last_layout=""

socat -u UNIX-CONNECT:"$socket" - |
while IFS= read -r event; do
    case "$event" in
        activelayout\>\>*)
            layout="${event#*,}"

            [[ "$layout" == "$last_layout" ]] && continue
            last_layout="$layout"

            case "$layout" in
                *English*)
                    name="English (US)"
                    ;;
                *Portuguese*)
                    name="Português (ABNT2)"
                    ;;
                *)
                    name="$layout"
                    ;;
            esac

            notification_id=$(notify-send \
                --app-name="Keyboard" \
                --icon="input-keyboard" \
                --expire-time=2000 \
                --replace-id="$notification_id" \
                --print-id \
                "Keyboard layout" \
                "$name")
            ;;
    esac
done
