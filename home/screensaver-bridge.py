# screensaver-bridge: answers apps that ask the desktop to stay awake.
#
# Browsers playing a video, Steam while a game runs or a controller is in
# use, and most video players ask over D-Bus: the org.freedesktop.ScreenSaver
# service, Inhibit(app, reason) -> cookie, then UnInhibit(cookie). This
# service takes those requests and turns each one into a logind "idle"
# inhibitor (systemd-inhibit --what=idle). The bar (quickshell power/
# Power.qml) watches logind's inhibitors and holds off dimming, locking,
# screen off and suspend while there is one. `systemd-inhibit --list`
# shows them, with the app and its reason.
#
# An app that quits or crashes without UnInhibit loses its inhibitors when
# it leaves the bus (NameOwnerChanged), so nothing keeps the machine awake
# by mistake.
#
# hypridle would take this name too; hypridle.conf tells it not to
# (ignore_dbus_inhibit). Run as a systemd user service (home/desktop.nix).

import asyncio
import subprocess

from dbus_next import BusType, Message, MessageType
from dbus_next.aio import MessageBus
from dbus_next.service import ServiceInterface, method

NAME = "org.freedesktop.ScreenSaver"


class Bridge:
    def __init__(self):
        self.cookies = {}  # cookie -> (sender, systemd-inhibit process)
        self.next_cookie = 1

    def inhibit(self, sender, app, reason):
        cookie = self.next_cookie
        self.next_cookie += 1
        # systemd-inhibit holds the inhibitor while its command runs;
        # killing it lets go.
        proc = subprocess.Popen(
            ["systemd-inhibit", "--what=idle", "--mode=block",
             "--who=" + (app or "unknown"), "--why=" + (reason or ""),
             "sleep", "infinity"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.cookies[cookie] = (sender, proc)
        print(f"+ {cookie} {app}: {reason} ({sender})", flush=True)
        return cookie

    def release(self, cookie):
        entry = self.cookies.pop(cookie, None)
        if entry:
            entry[1].terminate()
            entry[1].wait()
            print(f"- {cookie}", flush=True)

    def release_sender(self, sender):
        for cookie in [c for c, (s, _) in self.cookies.items() if s == sender]:
            self.release(cookie)


class ScreenSaver(ServiceInterface):
    # One object per path (apps use either), sharing one Bridge.
    def __init__(self, bridge):
        super().__init__(NAME)
        self.bridge = bridge
        self.sender = None  # set for each call by the message handler below

    @method(name="Inhibit")
    def inhibit(self, app: "s", reason: "s") -> "u":  # noqa: F821
        return self.bridge.inhibit(self.sender, app, reason)

    @method(name="UnInhibit")
    def uninhibit(self, cookie: "u"):  # noqa: F821
        self.bridge.release(cookie)

    # Asked by some apps; there is no screen saver to report on.
    @method(name="GetActive")
    def get_active(self) -> "b":  # noqa: F821
        return False

    @method(name="SimulateUserActivity")
    def simulate_user_activity(self):
        pass


async def main():
    bridge = Bridge()
    bus = await MessageBus(bus_type=BusType.SESSION).connect()
    objects = [ScreenSaver(bridge), ScreenSaver(bridge)]
    bus.export("/org/freedesktop/ScreenSaver", objects[0])
    bus.export("/ScreenSaver", objects[1])

    # dbus-next doesn't tell a method who called it. Message handlers added
    # with add_message_handler see every message before the exported
    # objects do, so this one notes the caller for the method about to run.
    def note_sender(msg):
        if msg.message_type == MessageType.METHOD_CALL and msg.interface == NAME:
            for o in objects:
                o.sender = msg.sender
        # an app left the bus: drop its inhibitors
        if msg.message_type == MessageType.SIGNAL and msg.member == "NameOwnerChanged":
            name, _, new_owner = msg.body
            if name.startswith(":") and new_owner == "":
                bridge.release_sender(name)
        return None
    bus.add_message_handler(note_sender)

    await bus.call(Message(
        destination="org.freedesktop.DBus", path="/org/freedesktop/DBus",
        interface="org.freedesktop.DBus", member="AddMatch", signature="s",
        body=["type='signal',interface='org.freedesktop.DBus',member='NameOwnerChanged'"]))
    await bus.request_name(NAME)
    await bus.wait_for_disconnect()


asyncio.run(main())
