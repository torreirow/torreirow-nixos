# Indicator in de KDE-systeembalk voor het podcastprofiel.
# Altijd zichtbaar: microfoon = uit, rode opnamepunt = aan. Klik wisselt via podcast-profiel.
import asyncio
import os
import sys

from dbus_next import BusType, Message, MessageType, NameFlag, PropertyAccess, RequestNameReply
from dbus_next.aio import MessageBus
from dbus_next.service import ServiceInterface, dbus_property, method, signal

SERVICE_NAME = "org.toorren.PodcastProfiel"
OBJECT_PATH = "/StatusNotifierItem"
WATCHER = "org.kde.StatusNotifierWatcher"
WATCHER_PATH = "/StatusNotifierWatcher"

DEVNULL = asyncio.subprocess.DEVNULL


def log(message):
    print(f"podcast-profiel-indicator: {message}", file=sys.stderr, flush=True)


class StatusNotifierItem(ServiceInterface):
    def __init__(self):
        super().__init__("org.kde.StatusNotifierItem")
        self._active = False

    @dbus_property(access=PropertyAccess.READ)
    def Category(self) -> "s":
        return "ApplicationStatus"

    @dbus_property(access=PropertyAccess.READ)
    def Id(self) -> "s":
        return "podcast-profiel"

    @dbus_property(access=PropertyAccess.READ)
    def Title(self) -> "s":
        return "Podcastprofiel: aan" if self._active else "Podcastprofiel: uit"

    @dbus_property(access=PropertyAccess.READ)
    def Status(self) -> "s":
        return "Active"

    @dbus_property(access=PropertyAccess.READ)
    def WindowId(self) -> "i":
        return 0

    @dbus_property(access=PropertyAccess.READ)
    def IconName(self) -> "s":
        return "media-record" if self._active else "audio-input-microphone"

    @dbus_property(access=PropertyAccess.READ)
    def IconPixmap(self) -> "a(iiay)":
        return []

    @dbus_property(access=PropertyAccess.READ)
    def IconThemePath(self) -> "s":
        return ""

    @dbus_property(access=PropertyAccess.READ)
    def OverlayIconName(self) -> "s":
        return ""

    @dbus_property(access=PropertyAccess.READ)
    def OverlayIconPixmap(self) -> "a(iiay)":
        return []

    @dbus_property(access=PropertyAccess.READ)
    def AttentionIconName(self) -> "s":
        return ""

    @dbus_property(access=PropertyAccess.READ)
    def AttentionIconPixmap(self) -> "a(iiay)":
        return []

    @dbus_property(access=PropertyAccess.READ)
    def AttentionMovieName(self) -> "s":
        return ""

    @dbus_property(access=PropertyAccess.READ)
    def ToolTip(self) -> "(sa(iiay)ss)":
        hint = (
            "Podcastprofiel staat aan — klik om uit te zetten"
            if self._active
            else "Podcastprofiel staat uit — klik om aan te zetten"
        )
        return ["", [], self.Title, hint]

    @dbus_property(access=PropertyAccess.READ)
    def ItemIsMenu(self) -> "b":
        return False

    @dbus_property(access=PropertyAccess.READ)
    def Menu(self) -> "o":
        return "/NO_DBUSMENU"

    @signal()
    def NewIcon(self):
        pass

    @signal()
    def NewOverlayIcon(self):
        pass

    @signal()
    def NewAttentionIcon(self):
        pass

    @signal()
    def NewTitle(self):
        pass

    @signal()
    def NewToolTip(self):
        pass

    @method()
    def Activate(self, x: "i", y: "i"):
        asyncio.get_event_loop().create_task(toggle())

    @method()
    def SecondaryActivate(self, x: "i", y: "i"):
        asyncio.get_event_loop().create_task(toggle())

    @method()
    def ContextMenu(self, x: "i", y: "i"):
        pass

    def set_active(self, active):
        if active == self._active:
            return
        self._active = active
        self.emit_properties_changed({
            "IconName": self.IconName,
            "Title": self.Title,
            "ToolTip": self.ToolTip,
        })
        self.NewIcon()
        self.NewTitle()
        self.NewToolTip()


async def is_active():
    try:
        proc = await asyncio.create_subprocess_exec(
            "systemctl", "--user", "is-active", "--quiet", "podcast-profiel.service",
            stdout=DEVNULL, stderr=DEVNULL,
        )
        return await proc.wait() == 0
    except Exception as exc:
        log(f"status lezen mislukt: {exc}")
        return False


_toggle_lock = asyncio.Lock()
item = None
owned = False


async def toggle():
    async with _toggle_lock:
        try:
            proc = await asyncio.create_subprocess_exec(
                os.environ.get("PODCAST_PROFIEL", "podcast-profiel"), "toggle",
                stdout=DEVNULL, stderr=DEVNULL,
            )
            await proc.wait()
        except Exception as exc:
            log(f"wisselen mislukt: {exc}")
        await asyncio.sleep(0.2)
        if item is not None:
            item.set_active(await is_active())


async def watcher_call(bus, interface, member, signature="", body=None):
    message = Message(
        destination=WATCHER,
        path=WATCHER_PATH,
        interface=interface,
        member=member,
        signature=signature,
        body=body or [],
    )
    return await bus.call(message)


async def ensure_registered(bus):
    try:
        reply = await watcher_call(
            bus, "org.freedesktop.DBus.Properties", "Get", "ss",
            ["org.kde.StatusNotifierWatcher", "RegisteredStatusNotifierItems"],
        )
        if reply.message_type == MessageType.METHOD_RETURN:
            items = [str(x).split("/")[0] for x in reply.body[0].value]
            if SERVICE_NAME in items:
                return
        reply = await watcher_call(
            bus, "org.kde.StatusNotifierWatcher", "RegisterStatusNotifierItem", "s",
            [SERVICE_NAME],
        )
        if reply.message_type == MessageType.METHOD_RETURN:
            log("geregistreerd in de systeembalk")
    except Exception:
        pass


async def acquire(bus):
    global owned
    reply = await bus.request_name(SERVICE_NAME, NameFlag.DO_NOT_QUEUE)
    if reply not in (RequestNameReply.PRIMARY_OWNER, RequestNameReply.ALREADY_OWNER):
        log("naam is al in gebruik")
        return
    owned = True
    await ensure_registered(bus)


async def release(bus):
    global owned
    owned = False
    try:
        await bus.release_name(SERVICE_NAME)
    except Exception:
        pass


async def registration_loop(bus):
    # De indicator is alleen zichtbaar als het profiel aan staat: dan bezitten we de busnaam en
    # registreren we het icoon. Bij uit geven we de naam vrij en verwijdert Plasma het icoon.
    while True:
        if owned:
            await ensure_registered(bus)
        await asyncio.sleep(5)


async def state_loop(bus):
    while True:
        active = await is_active()
        if active:
            item.set_active(True)
            if not owned:
                await acquire(bus)
        else:
            item.set_active(False)
            if owned:
                await release(bus)
        await asyncio.sleep(1)


async def main():
    global item
    bus = await MessageBus(bus_type=BusType.SESSION).connect()
    item = StatusNotifierItem()
    bus.export(OBJECT_PATH, item)
    asyncio.create_task(registration_loop(bus))
    await state_loop(bus)
    return 0

if __name__ == "__main__":
    try:
        sys.exit(asyncio.run(main()))
    except KeyboardInterrupt:
        sys.exit(0)
