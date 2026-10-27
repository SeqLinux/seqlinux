-- This module runs only in Seq Desktop's Hyprland session, never Plasma.
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprctl setcursor breeze_cursors 24")
    -- Keep startup failures visible without importing a stale desktop session.
    hl.exec_cmd('{ ~/.local/bin/seqshell-session start && qs -c seqlinux ipc call settings applyNotifications; } > "$XDG_RUNTIME_DIR/seqshell-startup.log" 2>&1')
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("swaync")
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("udiskie --notify")
end)
