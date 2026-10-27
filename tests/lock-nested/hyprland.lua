-- Isolated nested compositor fixture: no host startup scripts or keybinds.
hl.monitor({output = "", mode = "1280x720@60", scale = 1, position = "auto"})
hl.config({misc = {disable_hyprland_logo = true, disable_splash_rendering = true}, input = {kb_layout = "us,ru", kb_options = "grp:win_space_toggle"}})
