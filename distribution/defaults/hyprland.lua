-- Portable Seq Desktop defaults. User changes belong in separate local modules.
require("seqlinux.appearance")
require("seqlinux.keyboard")
require("seqlinux.keybinds")
require("seqlinux.startup")

hl.monitor({output="", mode="preferred", position="auto", scale="1"})
hl.env("XCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "breeze_cursors")
hl.config({input={follow_mouse=1,touchpad={natural_scroll=true}},
           cursor={enable_hyprcursor=false}, xwayland={force_zero_scaling=true}})
