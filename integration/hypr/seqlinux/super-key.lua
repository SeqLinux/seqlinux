-- Read only the managed plain-Super preference; preserve all other bindings.
local configHome = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local action = "launcher"
local file = io.open(configHome .. "/seqlinux/seqshell.ini", "r")
if file then
    local inSection = false
    for line in file:lines() do
        if line:match("^%[") then inSection = line:match("^%[SeqShell%]") ~= nil end
        if inSection then
            local value = line:match("^superTapAction=(%a+)%s*$")
            if value then action = value end
        end
    end
    file:close()
end
if action ~= "none" then
    hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd("qs -c seqlinux ipc call super tap"), {release = true})
end
