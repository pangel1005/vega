import asyncio

from server.core.hub import Hub
from server.device.activity import Activity, FullscreenWatch, kind_of, read_activity
from server.memory.personal import PersonalMemory
from server.memory.store import ConversationStore
from server.skills.status import PcSample


def test_kind_of_groups_programs_without_their_names() -> None:
    assert kind_of("Code.exe") == "code"
    assert kind_of("chrome.exe") == "browser"
    assert kind_of("Discord.exe") == "chat"
    assert kind_of("vlc.exe") == "video"
    assert kind_of("WINWORD.EXE") == "work"
    assert kind_of("LockApp.exe") == "locked"
    assert kind_of("algo-raro.exe") == "other"


def test_read_activity_never_raises() -> None:
    act = read_activity()
    assert act is None or (act.kind and act.idle >= 0)


def test_telemetry_carries_only_the_kind_and_idle_time() -> None:
    hub = Hub(
        PersonalMemory(ConversationStore(":memory:")),
        sample=lambda: PcSample(3, 1.0, 2.0),
        activity=lambda: Activity("browser", 42),
    )
    t = hub.telemetry()
    assert (t.activity, t.idle_s) == ("browser", 42)
    assert "chrome" not in t.model_dump_json()


def test_telemetry_without_activity() -> None:
    hub = Hub(PersonalMemory(ConversationStore(":memory:")), sample=lambda: PcSample(3, 1.0, 2.0))
    t = hub.telemetry()
    assert t.activity is None and t.idle_s is None
    asyncio.run(hub.send_telemetry())


def test_unknown_fullscreen_program_is_a_game_until_it_closes() -> None:
    now, alive = [0.0], [True]
    front: list[tuple[int, str] | None] = [(7, "juego-raro.exe")]
    watch = FullscreenWatch(lambda: front[0], lambda _pid: alive[0], lambda: now[0])
    assert not watch.active()  # recién abierto: aún no
    now[0] = 9
    assert watch.active()
    front[0] = (8, "chrome.exe")  # cambias de ventana un momento: sigue siendo la partida
    assert watch.active()
    alive[0] = False
    assert not watch.active()


def test_fullscreen_video_is_not_a_game() -> None:
    now = [0.0]
    watch = FullscreenWatch(lambda: (8, "chrome.exe"), lambda _pid: True, lambda: now[0])
    for now[0] in (0.0, 10.0, 60.0):
        assert not watch.active()
