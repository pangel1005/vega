"""Gastos: lo que gastas, en pesos dominicanos, por categoría y por mes. Sin voz.

Tres formas de apuntar:
1. **Solo, desde el banco** (con el PC encendido): las notificaciones del Banco Popular llegan al PC
   por Enlace Móvil; Vega reconoce los consumos («consumo», «compra», «débito»… con un importe en RD$)
   y los deja **pendientes de confirmar** (en la pantalla «Gastos» del teléfono o con un botón en
   Telegram). Nunca apunta un ingreso (depósitos, transferencias recibidas) como gasto.
2. **Por Telegram**: «300 comida», «1,250.50 transporte uber», «/gasto 85 ocio netflix».
3. **En la pantalla «Gastos» del teléfono**: importe y categoría con dos toques.

Todo vive en el PC (tabla `expenses`); el texto de las notificaciones del banco no se guarda: solo el
importe, el comercio y la categoría.
"""

from __future__ import annotations

import re
from collections.abc import Callable
from dataclasses import dataclass
from datetime import datetime, timedelta

from server.core.text import normalize
from server.memory.store import ConversationStore

CATEGORIES = ("comida", "transporte", "universidad", "ocio", "compras", "salud", "servicios", "otros")
MONTHS = (
    "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre",
    "noviembre", "diciembre",
)  # fmt: skip

# Palabras (en lo que escribes o en el nombre del comercio) que apuntan a cada categoría.
HINTS: dict[str, tuple[str, ...]] = {
    "comida": (
        "comida", "almuerzo", "desayuno", "cena", "pizza", "pollo", "burger", "mcdonald", "kfc",
        "wendy", "subway", "starbucks", "cafe", "restaurante", "pica pollo", "helado", "dominos",
        "pedidosya", "uber eats", "comedor", "cafeteria", "panaderia",
    ),
    "transporte": (
        "transporte", "uber", "didi", "indrive", "taxi", "guagua", "concho", "motoconcho", "metro",
        "gasolina", "combustible", "shell", "texaco", "esso", "total", "sunix", "parqueo", "peaje",
        "pasaje",
    ),
    "universidad": (
        "universidad", "uni", "intec", "matricula", "libro", "libreria", "fotocopia", "copias",
        "curso",
    ),
    "ocio": (
        "ocio", "steam", "epic", "netflix", "spotify", "disney", "hbo", "youtube", "playstation",
        "xbox", "nintendo", "cine", "caribbean cinemas", "palacio del cine", "juego", "discord",
        "twitch", "riot",
    ),
    "compras": (
        "compras", "super", "supermercado", "sirena", "nacional", "jumbo", "bravo", "ole",
        "pricesmart", "plaza lama", "ikea", "amazon", "temu", "shein", "aliexpress", "ropa",
        "tienda",
    ),
    "salud": (
        "salud", "farmacia", "carol", "medico", "clinica", "laboratorio", "medicina", "gimnasio",
        "gym",
    ),
    "servicios": (
        "servicios", "luz", "agua", "internet", "recarga", "claro", "altice", "viva", "ede",
        "edeeste", "edesur", "edenorte", "telefono", "factura", "alquiler",
    ),
}  # fmt: skip

_AMOUNT = re.compile(
    r"(?:rd\s?\$|dop|us\$|\$)\s?(\d[\d,]*(?:\.\d{1,2})?)|(\d[\d,]*(?:\.\d{1,2})?)\s?(?:dop|pesos)"
)
_PLAIN_AMOUNT = re.compile(
    r"^(?:/gasto\s+|gaste\s+|gasté\s+)?(?:rd\$\s?)?(\d[\d,]*(?:\.\d{1,2})?)\b\s*(.*)$", re.I
)
_SPENT = re.compile(r"\b(consumo|compra|debito|cargo|retiro|pago|transaccion|avance|adquisicion)\b")
_INCOME = re.compile(
    r"\b(deposito|depositado|recibiste|recibida|recibido|acreditad[oa]|abono|reembolso|devolucion|nomina|salario)\b"
)
_MERCHANT = re.compile(
    r"\ben\s+(.+?)(?:\s+(?:con|el|por|tarj\w*|desde|fecha|a las|hora|ref\w*)\b|[.;,]|$)", re.I
)
_DECLINED = re.compile(r"\b(rechazad[oa]|declinad[oa]|denegad[oa]|fallid[oa]|no aprobad[oa])\b")


def to_amount(text: str) -> float | None:
    """«1,250.50» → 1250.5 (las comas son de miles, como en el Popular)."""
    try:
        value = float(text.replace(",", ""))
    except ValueError:
        return None
    return value if 0 < value < 10_000_000 else None


_HINT_RES = {
    c: re.compile(r"\b(?:" + "|".join(re.escape(w.strip()) for w in ws) + r")\b") for c, ws in HINTS.items()
}


def guess_category(*texts: str) -> str:
    """La categoría por las palabras (palabras enteras: «uni» no es «uniforme»), o «otros»."""
    joined = " ".join(normalize(t) for t in texts if t)
    for category, pattern in _HINT_RES.items():
        if pattern.search(joined):
            return category
    return "otros"


@dataclass(frozen=True)
class BankHit:
    amount: float
    merchant: str
    category: str


def is_bank(app: str, title: str) -> bool:
    """¿Es una notificación del Banco Popular? (por Enlace Móvil llega con la app de origen como título)."""
    who = normalize(f"{app} {title}")
    return "popular" in who or "bpd" in who.split()


def parse_bank(text: str) -> BankHit | None:
    """Un consumo en una notificación del banco, o None (ingresos, rechazos, avisos sin importe…)."""
    said = normalize(text)
    if _INCOME.search(said) or _DECLINED.search(said) or not _SPENT.search(said):
        return None
    if re.search(r"\b(?:us\$|usd)\b|\bus\$", text.lower()):
        return None  # en dólares: no se mezcla con los pesos (apúntalo tú en RD$)
    m = _AMOUNT.search(text.lower())
    if not m:
        return None
    amount = to_amount(m.group(1) or m.group(2) or "")
    if amount is None:
        return None
    shop = _MERCHANT.search(text)
    merchant = " ".join(shop.group(1).split()).strip(" -:")[:60] if shop else ""
    if merchant and re.match(r"^(?:rd\$|\$|dop|\d)", merchant.lower()):  # «en RD$…»: no es un comercio
        merchant = ""
    shown = merchant.title() if merchant.isupper() else merchant
    return BankHit(amount, shown, guess_category(merchant) if merchant else guess_category(text))


def parse_text(text: str) -> tuple[float, str, str] | None:
    """«300 comida pizza» → (300, «comida», «pizza»). La categoría se adivina si no se dice.
    None si no hay importe."""
    m = _PLAIN_AMOUNT.match(text.strip())
    if not m:
        return None
    amount = to_amount(m.group(1))
    if amount is None:
        return None
    rest = m.group(2).strip()
    rest = re.sub(r"^(?:en|de|pesos|rd\$?)\s+", "", rest, flags=re.I)
    words = rest.split()
    first = normalize(words[0]) if words else ""
    if first in CATEGORIES:
        return amount, first, " ".join(words[1:])
    return amount, guess_category(rest), rest


@dataclass(frozen=True)
class Expense:
    id: int
    amount: float
    category: str
    note: str
    at: datetime
    source: str  # banco · telegram · telefono
    pending: bool  # del banco, sin confirmar todavía


@dataclass(frozen=True)
class MonthSummary:
    label: str  # «diciembre 2026»
    total: float
    week: float  # últimos 7 días
    by_category: list[tuple[str, float]]
    pending: list[Expense]
    recent: list[Expense]


def money(amount: float) -> str:
    """1250.5 → «RD$ 1,250.50»; 300 → «RD$ 300»."""
    return f"RD$ {amount:,.2f}" if amount % 1 else f"RD$ {amount:,.0f}"


class ExpenseBook:
    def __init__(self, store: ConversationStore, now: Callable[[], datetime] = datetime.now) -> None:
        self._db = store
        self._now = now

    def add(
        self,
        amount: float,
        category: str,
        note: str = "",
        source: str = "telefono",
        pending: bool = False,
        ref: str | None = None,
        at: datetime | None = None,
    ) -> int:
        category = category if category in CATEGORIES else "otros"
        when = (at or self._now()).isoformat(timespec="seconds")
        return self._db.execute(  # un INSERT devuelve el id nuevo
            "INSERT INTO expenses (amount, category, note, at, source, pending, ref)"
            " VALUES (?, ?, ?, ?, ?, ?, ?)",
            (round(amount, 2), category, note.strip()[:80], when, source, int(pending), ref),
        )

    def add_from_phone(
        self, amount: float, category: str, note: str = "", at: float | None = None, ref: str | None = None
    ) -> int | None:
        """Un gasto apuntado en el teléfono. Si se apuntó sin conexión trae su hora (que no puede ser futura
        ni de hace más de 60 días) y su marca: con una marca ya vista no se apunta otra vez (da None)."""
        if ref is not None and self._db.query("SELECT 1 FROM expenses WHERE ref = ?", (ref,)):
            return None
        when = None
        if at is not None:
            now = self._now()
            when = datetime.fromtimestamp(at, tz=now.tzinfo) if now.tzinfo else datetime.fromtimestamp(at)
            if when > now or (now - when).days > 60:
                when = None
        return self.add(amount, category, note, "telefono", ref=ref, at=when)

    def from_bank(self, text: str, ref: str) -> Expense | None:
        """Una notificación del banco: si es un consumo nuevo, queda pendiente de confirmar.
        Devuelve lo apuntado (None si no era un consumo o si esa notificación ya se había leído)."""
        if self._db.query("SELECT 1 FROM expenses WHERE ref = ?", (ref,)):
            return None
        hit = parse_bank(text)
        if hit is None:
            return None
        return self.get(
            self.add(hit.amount, hit.category, hit.merchant, source="banco", pending=True, ref=ref)
        )

    def get(self, expense_id: int) -> Expense | None:
        rows = self._db.query("SELECT * FROM expenses WHERE id = ?", (expense_id,))
        return _row(rows[0]) if rows else None

    def confirm(self, expense_id: int, category: str | None = None) -> bool:
        if category is not None and category in CATEGORIES:
            return (
                self._db.execute(
                    "UPDATE expenses SET pending = 0, category = ? WHERE id = ?", (category, expense_id)
                )
                > 0
            )
        return self._db.execute("UPDATE expenses SET pending = 0 WHERE id = ?", (expense_id,)) > 0

    def delete(self, expense_id: int) -> bool:
        return self._db.execute("DELETE FROM expenses WHERE id = ?", (expense_id,)) > 0

    def summary(self) -> MonthSummary:
        now = self._now()
        first = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
        week_ago = now - timedelta(days=7)
        rows = [_row(r) for r in self._db.query("SELECT * FROM expenses ORDER BY at DESC, id DESC")]
        done = [e for e in rows if not e.pending]
        month = [e for e in done if e.at >= first]
        by: dict[str, float] = {}
        for e in month:
            by[e.category] = by.get(e.category, 0.0) + e.amount
        return MonthSummary(
            label=f"{MONTHS[now.month - 1]} {now.year}",
            total=round(sum(e.amount for e in month), 2),
            week=round(sum(e.amount for e in done if e.at >= week_ago), 2),
            by_category=sorted(((c, round(v, 2)) for c, v in by.items()), key=lambda kv: kv[1], reverse=True),
            pending=[e for e in rows if e.pending][:20],
            recent=done[:15],
        )


def _row(r: object) -> Expense:
    return Expense(
        id=int(r["id"]), amount=float(r["amount"]), category=str(r["category"]), note=str(r["note"] or ""),  # type: ignore[index]
        at=datetime.fromisoformat(r["at"]), source=str(r["source"]), pending=bool(r["pending"]),  # type: ignore[index]
    )  # fmt: skip


def describe(s: MonthSummary) -> str:
    """El resumen para Telegram («/gastos»)."""
    lines = [f"💸 Gastos de {s.label}: {money(s.total)} (últimos 7 días: {money(s.week)})"]
    for category, amount in s.by_category[:8]:
        lines.append(f"• {category.capitalize()}: {money(amount)}")
    if s.pending:
        lines.append(f"\n⏳ {len(s.pending)} del banco por confirmar.")
    if not s.by_category and not s.pending:
        lines.append("Aún nada este mes. Escríbeme «300 comida» para apuntar un gasto.")
    return "\n".join(lines)
