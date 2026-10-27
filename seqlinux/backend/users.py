"""AccountsService data and profile editing; password/admin workflows remain trusted GUI."""
import os
import pwd
from common import ensure_auth_agent, launch_gui


def call(path, interface, method, parameters=None, signature=None, interactive=False):
    import gi
    from gi.repository import Gio, GLib
    bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    flags = Gio.DBusCallFlags.ALLOW_INTERACTIVE_AUTHORIZATION if interactive else Gio.DBusCallFlags.NONE
    return bus.call_sync("org.freedesktop.Accounts", path, interface, method,
                         GLib.Variant(signature, parameters) if signature else None,
                         None, flags, 90000 if interactive else 15000, None).unpack()


def get() -> dict:
    result = []
    for account in pwd.getpwall():
        if not 1000 <= account.pw_uid < 65534 or account.pw_shell.endswith(("nologin", "false")):
            continue
        path = call("/org/freedesktop/Accounts", "org.freedesktop.Accounts", "FindUserById", (account.pw_uid,), "(x)")[0]
        properties = call(path, "org.freedesktop.DBus.Properties", "GetAll", ("org.freedesktop.Accounts.User",), "(s)")[0]
        result.append({"uid": account.pw_uid, "name": account.pw_name, "fullName": properties.get("RealName", ""),
                       "home": account.pw_dir, "admin": properties.get("AccountType", 0) == 1,
                       "locked": properties.get("Locked", False), "current": account.pw_uid == os.getuid(),
                       "icon": properties.get("IconFile", ""), "objectPath": path})
    return {"users": result, "note": "Profile names are editable here. Passwords, new accounts and administrator roles use the trusted account editor."}


def rename(payload: dict) -> None:
    user = next((item for item in get()["users"] if item["uid"] == int(payload.get("uid", -1))), None)
    name = payload.get("fullName", "").strip()
    if not user or not name or len(name) > 128 or any(ord(char) < 32 for char in name):
        raise ValueError("Select a user and enter a valid display name")
    ensure_auth_agent()
    call(user["objectPath"], "org.freedesktop.Accounts.User", "SetRealName", (name,), "(s)", interactive=True)


def manage() -> None:
    ensure_auth_agent()
    launch_gui(["systemsettings", "kcm_users"], window_class="kdesystemsettings")
