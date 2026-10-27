-- Keep the distribution's visual defaults independent of laptop-specific rules.
hl.config({
    general={gaps_in=6,gaps_out=12,border_size=2,layout="dwindle",resize_on_border=true,
             col={active_border="rgba(72db85cc)",inactive_border="rgba(303830aa)"}},
    decoration={rounding=12,active_opacity=1.0,inactive_opacity=0.98,
                blur={enabled=true,size=4,passes=2,vibrancy=0.1}},
    animations={enabled=true},
    misc={force_default_wallpaper=0,disable_hyprland_logo=true},
    dwindle={preserve_split=true}
})
