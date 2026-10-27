// Native MPRIS adapter shared by panel media controls.
import Quickshell
import Quickshell.Services.Mpris

Scope {
    id: root

    readonly property var player: selectPlayer()
    readonly property bool available: player !== null && player !== undefined && player.trackTitle.length > 0
    readonly property bool playing: available && player.isPlaying
    readonly property string title: available ? player.trackTitle : ""
    readonly property string artist: available ? player.trackArtist : ""
    readonly property string artUrl: available ? player.trackArtUrl : ""
    readonly property string identity: available ? player.identity : ""

    function selectPlayer() {
        var players = Mpris.players.values || []
        for (var i = 0; i < players.length; ++i) {
            if (players[i].isPlaying)
                return players[i]
        }
        return players.length > 0 ? players[0] : null
    }

    function togglePlaying() {
        if (available && player.canTogglePlaying)
            player.togglePlaying()
    }

    function next() {
        if (available && player.canGoNext)
            player.next()
    }

    function previous() {
        if (available && player.canGoPrevious)
            player.previous()
    }
}
