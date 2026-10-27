# Notifications

Phase 4 compatibility layer keeps SwayNC as the notification daemon, subscribes
to count/DND events, exposes the count in the bar, and opens SwayNC history.
The service boundary can later be replaced by Quickshell NotificationServer.

Popup and history now use SeqShell's own stylesheet. NotificationAppearance
generates SwayNC CSS and merges timeout, position, width, and grouping preferences
from the custom SeqShell settings window. It preserves unrelated config keys
and reloads only after changed files have finished writing.

Running both servers at once is intentionally avoided because only one process
can own the Freedesktop Notifications D-Bus service.
