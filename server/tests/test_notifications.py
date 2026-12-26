from server.device.notifications import PcNotification, newest, title_and_body


def test_first_line_is_the_title_and_the_rest_the_text() -> None:
    assert title_and_body(["Ana", "¿Vienes a cenar?", "Responde"], "WhatsApp") == (
        "Ana",
        "¿Vienes a cenar? · Responde",
    )


def test_a_single_line_uses_the_app_as_title() -> None:
    assert title_and_body(["Nuevo mensaje"], "Discord") == ("Discord", "Nuevo mensaje")
    assert title_and_body(["", "  "], "Discord") == ("Discord", "")


def test_long_text_is_cut() -> None:
    title, body = title_and_body(["T" * 300, "x " * 400], "App")
    assert len(title) == 120 and title.endswith("…")
    assert len(body) <= 400


def test_newest_first_and_limited() -> None:
    items = [PcNotification(i, "A", "t", "", float(i), "") for i in range(30)]
    got = newest(items)
    assert len(got) == 15 and got[0].id == 29


class _Listener:
    """Centro de notificaciones de mentira (como el de Windows)."""

    def __init__(self, ids: list[int]) -> None:
        self.ids = ids

    async def get_notifications_async(self, kinds: object) -> list[object]:
        return [type("N", (), {"id": i})() for i in self.ids]

    def remove_notification(self, notification_id: int) -> None:
        self.ids.remove(notification_id)

    def clear_notifications(self) -> None:  # en apps de escritorio no hace nada (comprobado)
        pass


def test_clear_all_removes_every_notification_one_by_one() -> None:
    import asyncio

    from server.device.notifications import NotificationReader

    reader = NotificationReader()
    listener = _Listener(list(range(26)))  # más de las 15 que ve el teléfono
    reader._listener = listener
    assert asyncio.run(reader.dismiss(None)) is True
    assert listener.ids == []
    listener.ids = [7, 8]
    asyncio.run(reader.dismiss(7))
    assert listener.ids == [8]


# --- lo que viene del XML del aviso (foto de la persona, app del móvil) ---

from pathlib import Path  # noqa: E402

from server.device.notifications import without_twins  # noqa: E402
from server.device.toast_extra import parse, resolve  # noqa: E402

PHONE = (
    '<toast launch="ms-phone:x"><visual><binding template="ToastGeneric">'
    '<image id="1" src="file:///C:\\Users\\u\\AppData\\Local\\Packages\\Microsoft.YourPhone_8w\\TempState\\app_icons'
    '\\app_icon_net.whatsapp.WhatsApp_1.0.jpg" placement="appLogoOverride" hint-crop="square"/>'
    '<text id="1">WhatsApp</text><text id="2">Ana</text><text id="3">Hola 😄</text></binding></visual>'
    '<actions><action arguments="ToastNotificationPackageId=net.whatsapp.WhatsApp'
    '&amp;ToastNotificationAppName=WhatsApp"/>'
    "</actions></toast>"
)
DESKTOP = (
    '<toast><visual><binding template="ToastGeneric">'
    '<image placement="appLogoOverride" hint-crop="circle" src="ms-appdata:///local/fotos/ana.jpg"/>'
    "<text>Ana</text><text>Hola &#128516;</text></binding></visual></toast>"
)


def test_phone_link_says_the_real_app_and_its_icon() -> None:
    x = parse(PHONE, "Microsoft.YourPhone_8wekyb3d8bbwe!App")
    assert x.phone_app == "WhatsApp"
    assert x.texts == ["WhatsApp", "Ana", "Hola 😄"]
    assert x.image is not None and x.image.name.startswith("app_icon_") and not x.is_photo


def test_chat_app_brings_the_persons_photo() -> None:
    x = parse(DESKTOP, "5319275A.WhatsAppDesktop_cv1g1gvanyjgm!App")
    assert x.is_photo and x.phone_app == ""
    assert x.image is not None and x.image.parts[-4:] == (
        "5319275A.WhatsAppDesktop_cv1g1gvanyjgm",
        "LocalState",
        "fotos",
        "ana.jpg",
    )
    assert x.texts == ["Ana", "Hola 😄"]


def test_resolve_ignores_what_is_not_a_file() -> None:
    assert resolve("ms-appx:///Assets/logo.png", "P_1") is None
    assert resolve("https://x/y.png", "P_1") is None
    assert resolve("C:\\a\\b.png", "") == Path("C:\\a\\b.png")


def test_the_same_message_twice_keeps_the_one_with_photo() -> None:
    phone = PcNotification(1, "WhatsApp", "Ana", "Hola", 10.0, "i1")
    desk = PcNotification(2, "WhatsApp", "Ana", "Hola", 10.5, "i2", photo="p2")
    other = PcNotification(3, "WhatsApp", "Luis", "Hola", 11.0, "i1")
    assert without_twins([phone, desk, other]) == [desk, other]
