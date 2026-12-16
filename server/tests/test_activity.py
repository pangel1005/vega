import asyncio

from server.core.hub import Hub
from server.device.activity import Activity, kind_of, read_activity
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
