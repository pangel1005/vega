"""Gastos: el lector de avisos del banco, lo que se escribe por Telegram y el resumen del mes."""

from __future__ import annotations

import asyncio
from datetime import datetime, timedelta
from typing import Any

import pytest

from server.core.hub import Hub
from server.core.telegram import TelegramBridge
from server.device.notifications import PcNotification
from server.memory.personal import PersonalMemory
from server.memory.store import ConversationStore
from server.skills.expenses import (
    ExpenseBook,
    describe,
    guess_category,
    is_bank,
    money,
    parse_bank,
    parse_text,
)
from server.tests.test_telegram import NOW as TG_NOW
from server.tests.test_telegram import OWNER, Box, FakeApi, _text, message, press
from server.ws.protocol import ExpensesCommand, ExpensesEvent, client_message

NOW = datetime(2026, 12, 5, 16, 0)


@pytest.mark.parametrize(
    ("text", "amount", "merchant", "category"),
    [
        (
            "Popular: Consumo aprobado por RD$1,250.50 en UBER *TRIP con su tarjeta terminada en 1234",
            1250.5, "Uber *Trip", "transporte",
        ),
        (
            "Se ha realizado una compra de RD$ 350.00 en PIZZA HUT. Si no la reconoce llame al...",
            350.0, "Pizza Hut", "comida",
        ),
        ("Débito de DOP 2,000.00 por pago de factura CLARO", 2000.0, "", "servicios"),
        (
            "Compra con tu tarjeta *4321: $890 en SUPERMERCADO NACIONAL el 05/12",
            890.0, "Supermercado Nacional", "compras",
        ),
        ("Retiro en cajero por RD$3,000.00 el 05/12/2026", 3000.0, "cajero", "otros"),
        ("Consumo de 1,499.00 DOP en STEAM PURCHASE", 1499.0, "Steam Purchase", "ocio"),
    ],
)  # fmt: skip
def test_bank_purchases_are_read(text: str, amount: float, merchant: str, category: str) -> None:
    hit = parse_bank(text)
    assert hit is not None and (hit.amount, hit.merchant, hit.category) == (amount, merchant, category)


@pytest.mark.parametrize(
    "text",
    [
        "Transferencia recibida por RD$5,000.00 de JUAN PEREZ",  # ingreso
        "Depósito de RD$12,000.00 a tu cuenta",
        "Tu compra de RD$100 en STEAM fue rechazada",  # no se cobró
        "Consumo de US$ 15.99 en NETFLIX.COM",  # en dólares: no se mezcla
        "Popular: tu código de verificación es 482913",  # sin importe ni consumo
        "Nuevo inicio de sesión en App Popular",
    ],
)
def test_what_is_not_a_purchase_is_ignored(text: str) -> None:
    assert parse_bank(text) is None


def test_bank_notifications_are_recognised() -> None:
    assert is_bank("Enlace Móvil", "Popular") and is_bank("App Popular", "Alerta")
    assert not is_bank("Enlace Móvil", "WhatsApp")


def test_typed_expenses() -> None:
    assert parse_text("300 comida pizza con Ana") == (300.0, "comida", "pizza con Ana")
    assert parse_text("1,250.50 uber a la uni") == (1250.5, "transporte", "uber a la uni")
    assert parse_text("/gasto 85 ocio netflix") == (85.0, "ocio", "netflix")
    assert parse_text("gasté 200 en farmacia") == (200.0, "salud", "farmacia")
    assert parse_text("RD$ 50") == (50.0, "otros", "")
    assert parse_text("hola qué tal") is None and parse_text("0 comida") is None
    assert guess_category("uniforme del colegio") == "otros"  # «uni» no es «uniforme»


def test_the_book_keeps_the_month_by_category_and_bank_ones_wait_for_confirmation() -> None:
    clock = [NOW]
    book = ExpenseBook(ConversationStore(":memory:"), now=lambda: clock[0])
    book.add(300, "comida", "pizza")
    book.add(150, "transporte", "uber")
    found = book.from_bank("Consumo aprobado por RD$1,000.00 en PIZZA HUT", ref="n:7")
    assert found is not None and found.pending and found.amount == 1000 and found.category == "comida"
    assert book.from_bank("Consumo aprobado por RD$1,000.00 en PIZZA HUT", ref="n:7") is None  # ya leída
    s = book.summary()
    assert s.total == 450 and [e.id for e in s.pending] == [found.id]  # lo pendiente no suma todavía
    assert book.confirm(found.id)
    s = book.summary()
    assert s.total == 1450 and s.by_category[0] == ("comida", 1300) and not s.pending
    clock[0] = NOW + timedelta(days=30)  # en enero, diciembre ya no suma
    assert book.summary().total == 0 and book.summary().label == "enero 2027"


def test_confirm_can_change_the_category_and_delete_works() -> None:
    book = ExpenseBook(ConversationStore(":memory:"), now=lambda: NOW)
    e = book.from_bank("Compra de RD$ 500.00 en TIENDA X", ref="n:1")
    assert e is not None
    assert book.confirm(e.id, "universidad") and book.get(e.id).category == "universidad"  # type: ignore[union-attr]
    assert book.delete(e.id) and book.get(e.id) is None and not book.delete(e.id)


def test_money_and_summary_text() -> None:
    assert money(1250.5) == "RD$ 1,250.50" and money(300) == "RD$ 300"
    book = ExpenseBook(ConversationStore(":memory:"), now=lambda: NOW)
    assert "Aún nada este mes" in describe(book.summary())
    book.add(300, "comida")
    text = describe(book.summary())
    assert "diciembre 2026: RD$ 300" in text and "Comida: RD$ 300" in text


# --- Por Telegram ---


def bridge(api: FakeApi, book: ExpenseBook, changed: list[int] | None = None) -> tuple[TelegramBridge, Box]:
    box = Box()

    async def on_expense() -> None:
        if changed is not None:
            changed.append(1)

    b = TelegramBridge(
        api,  # type: ignore[arg-type]
        frozenset({OWNER}),
        box.answer,
        lambda: _text("ESTADO"),
        lambda: _text("PENDIENTE"),
        clock=lambda: TG_NOW + 5,
        expenses=book,
        on_expense=on_expense,
    )
    return b, box


def test_telegram_writes_an_expense_and_it_can_be_undone_or_recategorised() -> None:
    changed: list[int] = []
    api, book = FakeApi(), ExpenseBook(ConversationStore(":memory:"), now=lambda: NOW)
    b, box = bridge(api, book, changed)
    asyncio.run(b.handle(message("300 comida pizza")))
    assert box.asked == []  # no pasa por el modelo
    assert api.sent[-1][1] == "✅ Apuntado: RD$ 300 · Comida (pizza)\nEste mes: RD$ 300" and changed == [1]
    row = api.buttons[-1]["inline_keyboard"][0]
    assert [x["callback_data"] for x in row] == ["exp:cats:1", "exp:del:1"]
    asyncio.run(b.handle(press("exp:cats:1")))
    cats = [x["callback_data"] for r in api.edits[-1]["reply_markup"]["inline_keyboard"] for x in r]
    assert "exp:set:1:ocio" in cats and len(cats) == 8
    asyncio.run(b.handle(press("exp:set:1:ocio", update_id=10)))
    assert book.get(1).category == "ocio" and "Ocio" in api.edits[-1]["text"]  # type: ignore[union-attr]
    asyncio.run(b.handle(press("exp:del:1", update_id=11)))
    assert book.get(1) is None and api.edits[-1]["text"].startswith("↩️ Borrado.")
    asyncio.run(b.handle(press("exp:del:1", update_id=12)))
    assert api.edits[-1]["text"] == "Ese gasto ya no está."


def test_telegram_commands_and_questions_that_are_not_expenses() -> None:
    api, book = FakeApi(), ExpenseBook(ConversationStore(":memory:"), now=lambda: NOW)
    b, box = bridge(api, book)
    asyncio.run(b.handle(message("/gasto 85 ocio netflix")))
    assert book.summary().total == 85
    asyncio.run(b.handle(message("/gasto")))
    assert "Dime el importe" in api.sent[-1][1]
    asyncio.run(b.handle(message("/gastos")))
    assert "diciembre 2026: RD$ 85" in api.sent[-1][1]
    asyncio.run(b.handle(message("¿cuánto es 3 por 4?")))
    assert box.asked == ["¿cuánto es 3 por 4?"]  # lo que no empieza por un importe va a Vega


def test_without_expenses_numbers_go_to_vega() -> None:
    api = FakeApi()
    box = Box()
    b = TelegramBridge(
        api, frozenset({OWNER}), box.answer, lambda: _text("E"), lambda: _text("P"), clock=lambda: TG_NOW + 5,  # type: ignore[arg-type]
    )  # fmt: skip
    asyncio.run(b.handle(message("300 comida")))
    assert box.asked == ["300 comida"]


# --- Del banco, por el hub ---


def _bank(i: int, body: str, title: str = "Popular") -> PcNotification:
    return PcNotification(id=i, app="Enlace Móvil", title=title, body=body, at=1_000.0 + i, icon="")


class Notes:
    def __init__(self, items: list[PcNotification]) -> None:
        self.items = items

    async def read(self) -> list[PcNotification]:
        return self.items


class Phone:
    def __init__(self) -> None:
        self.events: list[Any] = []

    async def send_event(self, event: Any) -> None:
        self.events.append(event)

    def __getattr__(self, name: str) -> Any:
        async def nothing(*_: Any, **__: Any) -> None: ...

        return nothing


def test_a_popular_purchase_becomes_pending_and_is_offered_on_telegram_once() -> None:
    store = ConversationStore(":memory:")
    book = ExpenseBook(store, now=lambda: NOW)
    notes = Notes([
        _bank(1, "Consumo aprobado por RD$1,250.50 en UBER *TRIP con su tarjeta terminada en 1234"),
        _bank(2, "Transferencia recibida por RD$5,000.00"),  # ingreso: no
        _bank(3, "Compra de RD$ 99 en STEAM", title="WhatsApp"),  # no es del banco
    ])  # fmt: skip
    hub = Hub(PersonalMemory(store), notifications=notes, expenses=book)  # type: ignore[arg-type]
    phone = Phone()
    hub.add(phone, "phone")
    api = FakeApi()
    b, _ = bridge(api, book)
    hub.on_bank_expense.append(b.offer_expense)

    async def go() -> None:
        await hub.send_notifications()
        notes.items = [*notes.items, _bank(4, "Otro aviso del Popular sin importe")]
        await hub.send_notifications()  # la del Uber ya se leyó: no se repite

    asyncio.run(go())
    pending = book.summary().pending
    assert [(e.amount, e.note, e.category, e.source) for e in pending] == [
        (1250.5, "Uber *Trip", "transporte", "banco")
    ]
    assert len(api.sent) == 1 and api.sent[0][1].startswith("💳 Banco Popular: RD$ 1,250.50 en Uber *Trip")
    expenses = [e for e in phone.events if isinstance(e, ExpensesEvent)]
    assert expenses and expenses[-1].pending[0].amount == 1250.5 and expenses[-1].total == 0
    asyncio.run(b.handle(press(f"exp:ok:{pending[0].id}")))
    assert book.summary().total == 1250.5 and not book.summary().pending
    asyncio.run(b.handle(press(f"exp:no:{pending[0].id}", update_id=10)))  # ya apuntado: «no» no lo borra
    assert book.summary().total == 1250.5 and api.edits[-1]["text"].startswith("Ya estaba apuntado")


def test_the_phone_screen_adds_confirms_and_deletes() -> None:
    store = ConversationStore(":memory:")
    book = ExpenseBook(store, now=lambda: NOW)
    hub = Hub(PersonalMemory(store), expenses=book)
    phone = Phone()
    hub.add(phone, "phone")
    bank = book.from_bank("Compra de RD$ 500.00 en TIENDA X", ref="n:1")
    assert bank is not None
    msg = client_message.validate_python(
        {"type": "expenses", "action": "add", "amount": 300, "category": "comida", "note": "pizza"}
    )
    assert isinstance(msg, ExpensesCommand)

    async def go() -> None:
        await hub.expenses(msg.action, msg.amount, msg.category, msg.note, msg.id)
        await hub.expenses("confirm", category="universidad", expense_id=bank.id)
        await hub.send_expenses()  # sin cambios: no repite

    asyncio.run(go())
    events = [e for e in phone.events if isinstance(e, ExpensesEvent)]
    assert len(events) == 2 and events[-1].total == 800 and events[-1].label == "diciembre 2026"
    assert [(c.category, c.amount) for c in events[-1].by_category] == [("universidad", 500), ("comida", 300)]
    assert events[-1].categories[0] == "comida" and not events[-1].pending
    asyncio.run(hub.expenses("delete", expense_id=bank.id))
    assert book.summary().total == 300


def test_lo_apuntado_sin_conexion_llega_con_su_hora_y_no_se_repite() -> None:
    store = ConversationStore(":memory:")
    book = ExpenseBook(store, now=lambda: NOW)
    hub = Hub(PersonalMemory(store), expenses=book)
    hub.add(Phone(), "phone")
    earlier = (NOW - timedelta(hours=5)).timestamp()
    msg = client_message.validate_python(
        {
            "type": "expenses",
            "action": "add",
            "amount": 150,
            "category": "comida",
            "at": earlier,
            "ref": "tel:0a1b2c3d-4e5f",
        }
    )
    assert isinstance(msg, ExpensesCommand)

    async def go() -> None:
        for _ in range(2):  # la cola se mandó dos veces (se cortó a medias): se apunta una
            await hub.expenses(msg.action, msg.amount, msg.category, msg.note, msg.id, at=msg.at, ref=msg.ref)

    asyncio.run(go())
    summary = book.summary()
    assert summary.total == 150 and len(summary.recent) == 1
    assert summary.recent[0].at == NOW - timedelta(hours=5)
    # Una hora futura (reloj del teléfono mal) se ignora: se apunta ahora.
    book.add_from_phone(20, "otros", at=(NOW + timedelta(days=2)).timestamp())
    assert book.summary().recent[0].at == NOW
