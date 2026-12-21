-- SeqLinux keybindings

local mainMod = "SUPER"

local terminal    = "kitty"
local fileManager = [[if command -v dolphin >/dev/null 2>&1; then exec dolphin; fi; exec xdg-open "$HOME"]]
local launcher    = "sh -c 'qs -c seqlinux ipc call launcher toggle >/dev/null 2>&1 || exec wofi --show drun --width 520 --height 420 --prompt Applications'"
local browser     = "firefox"

hl.bind(mainMod .. " + K", hl.dsp.exec_cmd("python3 ~/.config/seqlinux/keybinds/seq-keybinds.py")) -- Keybinds

hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(terminal)) -- Terminal
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exec_cmd("env SEQ_TERMINAL_CLEAN=1 kitty")) -- Clean Terminal

hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(browser)) -- Browser

hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(launcher)) -- Launcher

-- Plain Super is separately configurable; Super+R remains an explicit launcher.
dofile((os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr/seqlinux/super-key.lua")

hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("~/.config/seqlinux/scripts/seq-clipboard")) -- Clipboard

hl.bind("SUPER + L", hl.dsp.exec_cmd("~/.local/bin/seq-lock")) -- Lock screen

hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("~/.config/seqlinux/scripts/seq-screenshot-area")) -- Screenshot Area
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("~/.config/seqlinux/scripts/seq-screenshot-full")) -- Screenshot Full

local closeWindowBind = hl.bind(mainMod .. " + C", hl.dsp.window.close()) -- Close window

hl.bind(mainMod .. " + ESCAPE", hl.dsp.exec_cmd("~/.config/seqlinux/scripts/seq-power")) -- Power Menu

hl.bind(mainMod .. " + M", hl.dsp.exit()) -- Exit

hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager)) -- File Manager

hl.bind(mainMod .. " + N", hl.dsp.window.float({ action = "toggle" })) -- Floating window

hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" })) -- Move focus left
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" })) -- Move focus right
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" })) -- Move focus up
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" })) -- Move focus down

for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i})) -- Switch workspaces
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i })) -- Move window and Switch workspaces
end

-- Scroll through existing workspaces
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
local brightnessUp = "sh -c 'qs -c seqlinux ipc call osd brightnessUp >/dev/null 2>&1 || exec ~/.config/seqlinux/scripts/seq-brightness up'"
local brightnessDown = "sh -c 'qs -c seqlinux ipc call osd brightnessDown >/dev/null 2>&1 || exec ~/.config/seqlinux/scripts/seq-brightness down'"

hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(brightnessUp),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(brightnessDown), { locked = true, repeating = true })

-- Multimedia keys for music (playerctl needed)
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

