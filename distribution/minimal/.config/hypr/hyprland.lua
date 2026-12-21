-- A standalone Hyprland session. No Quickshell or SeqShell IPC is required.
hl.env("XCURSOR_THEME", "breeze_cursors")
hl.env("XCURSOR_SIZE", "24")
hl.monitor({output="",mode="preferred",position="auto",scale="1"})
hl.config({
    cursor={enable_hyprcursor=false},
    general={gaps_in=5,gaps_out=10,border_size=2},
    decoration={rounding=10},
    misc={disable_hyprland_logo=true,force_default_wallpaper=0}
})
local config = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config"))
dofile(config .. "/hypr/keyboard.lua")
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprctl setcursor breeze_cursors 24")
    hl.exec_cmd("waybar")
    hl.exec_cmd("swaync")
    hl.exec_cmd("~/.local/bin/seq-hyprland-wallpaper")
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
end)
hl.bind("SUPER + Q", hl.dsp.exec_cmd("kitty"))
hl.bind("SUPER + R", hl.dsp.exec_cmd("wofi --show drun"))
hl.bind("SUPER + E", hl.dsp.exec_cmd([[if command -v dolphin >/dev/null 2>&1; then exec dolphin; fi; exec xdg-open "$HOME"]]))
hl.bind("SUPER + C", hl.dsp.window.close())
hl.bind("SUPER + M", hl.dsp.exit())
hl.bind("SUPER + L", hl.dsp.exec_cmd("hyprlock"))
for index=1,10 do
    hl.bind("SUPER + " .. index%10, hl.dsp.focus({workspace=index}))
    hl.bind("SUPER + SHIFT + " .. index%10, hl.dsp.window.move({workspace=index}))
end
for _, direction in ipairs({"left","right","up","down"}) do
    hl.bind("SUPER + " .. direction, hl.dsp.focus({direction=direction}))
end
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), {mouse=true})
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), {mouse=true})
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), {locked=true,repeating=true})
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), {locked=true,repeating=true})
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), {locked=true})
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set +5%"), {locked=true,repeating=true})
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), {locked=true,repeating=true})
