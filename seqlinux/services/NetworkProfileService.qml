// On-demand profile editing through validated nmcli argument arrays, never shell interpolation.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property var profiles: []
    property string selectedUuid: ""
    property string selectedName: ""
    property string method: "auto"
    property string addresses: ""
    property string gateway: ""
    property string dns: ""
    property bool automaticDns: true
    property bool autoconnect: true
    property string status: ""
    readonly property bool busy: readProfile.running || writeProfile.running || activate.running
    signal loaded
    function refresh() {
        if (!listProfiles.running)
            listProfiles.running = true
    }
    function splitEscaped(line) {
        var result = [], word = "", escaped = false
        for (var i = 0; i < line.length; ++i) {
            var c = line[i]
            if (escaped) {
                word += c
                escaped = false
            } else if (c === "\\")
                escaped = true
            else if (c === ":") {
                result.push(word)
                word = ""
            } else
                word += c
        }
        result.push(word)
        return result
    }
    function select(profile) {
        if (busy)
            return
        selectedUuid = profile.uuid
        selectedName = profile.name
        status = "Loading profile…"
        readProfile.command = ["nmcli", "-g",
                               "ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns,ipv4.ignore-auto-dns,connection.autoconnect",
                               "connection", "show", "uuid", selectedUuid]
        readProfile.running = true
    }
    function validIp(value) {
        if (!/^\d{1,3}(\.\d{1,3}){3}$/.test(value))
            return false
        return value.split(".").every(function (part) {
            return Number(part) <= 255
        })
    }
    function save(mode, address, route, servers, autoDns, autoConnect) {
        if (busy || !selectedUuid || ["auto", "manual"].indexOf(mode) < 0)
            return
        address = address.trim()
        route = route.trim()
        servers = servers.trim()
        var addressList = address ? address.split(/\s*,\s*/) : []
        if (mode === "manual" && (addressList.length === 0 || !addressList.every(function (item) {
            var pair = item.split("/")
            return pair.length === 2 && validIp(pair[0]) && /^\d{1,2}$/.test(pair[1]) && Number(pair[1]) <= 32
        }))) {
            status = "Enter an IPv4 address with a prefix, e.g. 192.168.1.50/24."
            return
        }
        if (route && !validIp(route)) {
            status = "Enter a valid IPv4 gateway."
            return
        }
        var serverList = servers ? servers.split(/[\s,]+/) : []
        if (!serverList.every(validIp)) {
            status = "Enter valid IPv4 DNS addresses separated by commas."
            return
        }
        writeProfile.command = ["nmcli", "connection", "modify", "uuid", selectedUuid, "ipv4.method", mode, "ipv4.addresses",
                                mode === "manual" ? addressList.join(",") : "", "ipv4.gateway", mode
                                === "manual" ? route : "", "ipv4.dns", serverList.join(","),
                                "ipv4.ignore-auto-dns", autoDns ? "no" : "yes", "connection.autoconnect",
                                autoConnect ? "yes" : "no"]
        status = "Saving network profile…"
        writeProfile.running = true
    }
    function reconnect() {
        if (busy || !selectedUuid)
            return
        status = "Reconnecting…"
        activate.command = ["nmcli", "connection", "up", "uuid", selectedUuid]
        activate.running = true
    }
    Process {
        id: listProfiles
        environment: ({
                          LANG: "C",
                          LC_ALL: "C"
                      })
        command: ["nmcli", "-t", "-f", "UUID,NAME,TYPE,DEVICE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.profiles = text.trim().split("\n").map(root.splitEscaped).filter(function (parts) {
                    return parts.length >= 4 && ["802-11-wireless", "802-3-ethernet"].indexOf(parts[2]) >= 0
                }).map(function (parts) {
                    return {
                        uuid: parts[0],
                        name: parts[1],
                        type: parts[2],
                        device: parts[3]
                    }
                })
                if (!root.profiles.some(function (profile) {
                    return profile.uuid === root.selectedUuid
                })) {
                    var active = root.profiles.find(function (profile) {
                        return profile.device.length > 0
                    }) || root.profiles[0]
                    if (active)
                        root.select(active)
                    else
                        root.selectedUuid = ""
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) {
                                  root.status = text.trim()
                                  console.error("SeqShell network profiles:", text.trim())
                              }
        }
    }
    Process {
        id: readProfile
        environment: ({
                          LANG: "C",
                          LC_ALL: "C"
                      })
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n")
                if (lines.length < 6)
                    return
                root.method = lines[0]
                root.addresses = lines[1]
                root.gateway = lines[2]
                root.dns = lines[3]
                root.automaticDns = lines[4] !== "yes"
                root.autoconnect = lines[5] === "yes"
                root.status = ""
                root.loaded()
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) {
                                  root.status = text.trim()
                                  console.error("SeqShell network profile:", text.trim())
                              }
        }
    }
    Process {
        id: writeProfile
        environment: ({
                          LANG: "C",
                          LC_ALL: "C"
                      })
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) {
                                  root.status = text.trim()
                                  console.error("SeqShell network profile save:", text.trim())
                              }
        }
        onExited: function (code) {
            if (code === 0)
                root.status = "Profile saved. Reconnect to apply; this may briefly interrupt your connection."
        }
    }
    Process {
        id: activate
        environment: ({
                          LANG: "C",
                          LC_ALL: "C"
                      })
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) {
                                  root.status = text.trim()
                                  console.error("SeqShell network reconnect:", text.trim())
                              }
        }
        onExited: function (code) {
            if (code === 0) {
                root.status = "Connection activated."
                root.refresh()
            }
        }
    }
}
