-- The ISO opens the installer directly, without SeqShell, Plasma or SDDM.
hl.monitor({output="",mode="preferred",position="auto",scale="1"})
hl.env("XCURSOR_THEME", "breeze_cursors")
hl.env("XCURSOR_SIZE", "24")
hl.config({general={gaps_in=0,gaps_out=0,border_size=0},
           cursor={enable_hyprcursor=false},
           decoration={rounding=0},animations={enabled=false},
           misc={disable_hyprland_logo=true,force_default_wallpaper=0}})
-- Separate workspaces keep fullscreen terminal windows from obscuring the wizard.
hl.window_rule({name="installer-window",match={class="org.seqlinux.Installer"},workspace="1",fullscreen=true})
hl.window_rule({name="recovery-terminal",match={class="org.seqlinux.InstallerTerminal"},workspace="2",fullscreen=true})
-- Recovery actions stay available even when the installer window cannot load.
hl.bind("SUPER + Q", hl.dsp.exec_cmd("/usr/bin/seq-installer-terminal"))
hl.bind("SUPER + I", hl.dsp.exec_cmd("/usr/bin/seq-installer"))
hl.bind("SUPER + D", hl.dsp.exec_cmd("/usr/bin/seq-installer-terminal --diagnostics"))
-- NetworkManager's bundled connection editor also works without a desktop shell.
hl.bind("SUPER + N", hl.dsp.exec_cmd("foot --app-id=org.seqlinux.InstallerTerminal nmtui"))
hl.bind("ALT + TAB", function()
    local current = hl.get_active_workspace()
    local target = current and current.id == 1 and 2 or 1
    if hl.get_workspace(target) then
        hl.dispatch(hl.dsp.focus({workspace=target}))
    end
end)
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprctl setcursor breeze_cursors 24")
    hl.exec_cmd("/usr/bin/seq-installer")
end)
