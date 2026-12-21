-- Explicit commands and native Lua dispatch keep bindings easy to extend.
local mainMod = "SUPER"
local launcher = "qs -c seqlinux ipc call launcher toggle"
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(launcher))
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("~/.local/bin/seq-render run -- kitty"))
-- Recovery remains available even when a forced GPU preference cannot render.
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exec_cmd("~/.local/bin/seq-render run-software -- kitty"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd([[if command -v dolphin >/dev/null 2>&1; then exec ~/.local/bin/seq-render run -- dolphin; fi; exec xdg-open "$HOME"]]))
hl.bind(mainMod .. " + K", hl.dsp.exec_cmd("qs -c seqlinux ipc call settings toggle"))
hl.bind(mainMod .. " + ESCAPE", hl.dsp.exec_cmd("qs -c seqlinux ipc call menu toggle"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("~/.local/bin/seq-lock"))
hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exit())
hl.bind(mainMod .. " + N", hl.dsp.window.float({action="toggle"}))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("~/.local/bin/seq-screenshot-area"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("~/.local/bin/seq-screenshot-full"))
dofile((os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr/seqlinux/super-key.lua")
for _, direction in ipairs({"left","right","up","down"}) do
    hl.bind(mainMod .. " + " .. direction, hl.dsp.focus({direction=direction}))
end
for i=1,10 do
    hl.bind(mainMod .. " + " .. i%10, hl.dsp.focus({workspace=i}))
    hl.bind(mainMod .. " + SHIFT + " .. i%10, hl.dsp.window.move({workspace=i}))
end
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), {mouse=true})
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), {mouse=true})
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), {locked=true,repeating=true})
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), {locked=true,repeating=true})
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), {locked=true})
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("qs -c seqlinux ipc call osd brightnessUp"), {locked=true,repeating=true})
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("qs -c seqlinux ipc call osd brightnessDown"), {locked=true,repeating=true})
