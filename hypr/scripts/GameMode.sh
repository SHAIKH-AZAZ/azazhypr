#!/usr/bin/env bash
# Game mode: turns off animations, shadows, blur, gaps and rounding for the
# session. Running it again reloads the config, which restores them.
# Hyprland's Lua config has no `hyprctl keyword`; settings go through eval.

if [ "$(hyprctl getoption animations:enabled -j | jq -r .bool)" = true ]; then
    hyprctl eval 'hl.config({
        animations = { enabled = false },
        decoration = { rounding = 0, shadow = { enabled = false }, blur = { enabled = false } },
        general = { gaps_in = 0, gaps_out = 0, border_size = 1 },
    })' >/dev/null
    notify-send -e -u low "Game mode" "Enabled"
else
    hyprctl reload >/dev/null
    notify-send -e -u low "Game mode" "Disabled"
fi
