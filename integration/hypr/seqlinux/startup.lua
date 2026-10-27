hl.on("hyprland.start", function()
    -- Start the supervised shell; its helper retains Waybar as a recoverable fallback.
    hl.exec_cmd("~/.local/bin/seqshell-session start")
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("udiskie --notify")
end)
