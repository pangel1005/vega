"""Historial de conversaciones en SQLite (con búsqueda de texto FTS5).

Se usa el `sqlite3` de la biblioteca estándar, sin ORM: menos dependencias para
que el servidor pueda correr también en equipos modestos. El esquema se versiona
con `PRAGMA user_version`; cada migración se aplica una sola vez, en orden.
"""

from __future__ import annotations

import sqlite3
import threading
from dataclasses import dataclass
from datetime import UTC, datetime
from pathlib import Path

from server.llm.base import ChatMessage, Role

MIGRATIONS: list[str] = [
    # v1: conversaciones, mensajes y un índice de texto completo sobre los mensajes.
    """
    CREATE TABLE conversations (
        id          INTEGER PRIMARY KEY,
        started_at  TEXT NOT NULL
    );
    CREATE TABLE messages (
        id               INTEGER PRIMARY KEY,
        conversation_id  INTEGER NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
        role             TEXT NOT NULL CHECK (role IN ('user', 'assistant')),
        content          TEXT NOT NULL,
        created_at       TEXT NOT NULL
    );
    CREATE INDEX messages_by_conversation ON messages(conversation_id, id);
    CREATE VIRTUAL TABLE messages_fts USING fts5(
        content, content='messages', content_rowid='id', tokenize='unicode61 remove_diacritics 2'
    );
    CREATE TRIGGER messages_ai AFTER INSERT ON messages BEGIN
        INSERT INTO messages_fts(rowid, content) VALUES (new.id, new.content);
    END;
    CREATE TRIGGER messages_ad AFTER DELETE ON messages BEGIN
        INSERT INTO messages_fts(messages_fts, rowid, content) VALUES ('delete', old.id, old.content);
    END;
    """,
    # v2: memoria personal (datos del usuario), notas y recordatorios/temporizadores.
    """
    CREATE TABLE facts (
        id          INTEGER PRIMARY KEY,
        text        TEXT NOT NULL,
        created_at  TEXT NOT NULL
    );
    CREATE TABLE notes (
        id          INTEGER PRIMARY KEY,
        text        TEXT NOT NULL,
        created_at  TEXT NOT NULL
    );
    CREATE TABLE reminders (
        id            INTEGER PRIMARY KEY,
        kind          TEXT NOT NULL CHECK (kind IN ('reminder', 'timer')),
        text          TEXT NOT NULL,
        due_at        TEXT NOT NULL,   -- hora local del PC, ISO 8601 sin zona
        created_at    TEXT NOT NULL,
        delivered_at  TEXT,            -- NULL = pendiente de avisar
        cancelled     INTEGER NOT NULL DEFAULT 0
    );
    CREATE INDEX reminders_pending ON reminders(delivered_at, cancelled, due_at);
    """,
    # v3: entregas de la universidad (Moodle). Cada tarea sabe qué avisos ya se programaron para ella.
    """
    CREATE TABLE tasks (
        uid           TEXT PRIMARY KEY,
        title         TEXT NOT NULL,
        course        TEXT NOT NULL DEFAULT '',
        due_at        TEXT NOT NULL,             -- hora local del PC, ISO 8601 sin zona
        url           TEXT NOT NULL DEFAULT '',
        done          INTEGER NOT NULL DEFAULT 0,
        alerted       TEXT NOT NULL DEFAULT '',  -- minutos de antelación ya programados, separados por comas
        reminder_ids  TEXT NOT NULL DEFAULT '',  -- recordatorios creados para esta tarea
        seen_at       TEXT NOT NULL              -- última sincronización en que Moodle la devolvió
    );
    """,
    # v4: la racha del gimnasio (un día por fila, fecha local del PC).
    """
    CREATE TABLE gym (
        day  TEXT PRIMARY KEY,   -- AAAA-MM-DD
        at   TEXT NOT NULL       -- cuándo se encendió la llama
    );
    """,
    # v5: el modo estudio (un bloque de enfoque terminado por fila).
    """
    CREATE TABLE study (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        started_at  TEXT NOT NULL,    -- cuándo empezó el bloque (hora local)
        minutes     INTEGER NOT NULL,
        course      TEXT NOT NULL     -- la materia (de Moodle) o «Sin materia»
    );
    """,
    # v6: los gastos (en RD$). Los del banco llegan pendientes de confirmar.
    """
    CREATE TABLE expenses (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        amount    REAL NOT NULL,
        category  TEXT NOT NULL,
        note      TEXT NOT NULL DEFAULT '',
        at        TEXT NOT NULL,
        source    TEXT NOT NULL,       -- banco · telegram · telefono
        pending   INTEGER NOT NULL DEFAULT 0,
        ref       TEXT UNIQUE          -- la notificación del banco de la que salió (para no repetirla)
    );
    """,
]


@dataclass(frozen=True)
class StoredMessage:
    id: int
    conversation_id: int
    role: Role
    content: str
    created_at: str

    def as_chat(self) -> ChatMessage:
        return ChatMessage(self.role, self.content)


def _now() -> str:
    return datetime.now(UTC).isoformat(timespec="seconds")


class ConversationStore:
    """Acceso al historial. Seguro para usar desde varios hilos (un candado por almacén)."""

    def __init__(self, path: Path | str) -> None:
        if isinstance(path, Path):
            path.parent.mkdir(parents=True, exist_ok=True)
        self._lock = threading.Lock()
        self._db = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self._db.row_factory = sqlite3.Row
        self._db.execute("PRAGMA foreign_keys = ON")
        self._db.execute("PRAGMA journal_mode = WAL")
        self._migrate()

    def _migrate(self) -> None:
        with self._lock:
            version: int = self._db.execute("PRAGMA user_version").fetchone()[0]
            for number, script in enumerate(MIGRATIONS[version:], start=version + 1):
                self._db.executescript(f"BEGIN;\n{script}\nPRAGMA user_version = {number};\nCOMMIT;")

    @property
    def schema_version(self) -> int:
        with self._lock:
            return int(self._db.execute("PRAGMA user_version").fetchone()[0])

    def close(self) -> None:
        with self._lock:
            self._db.close()

    # Acceso genérico para otros módulos que comparten la base (memoria personal).

    def query(self, sql: str, params: tuple[object, ...] = ()) -> list[sqlite3.Row]:
        with self._lock:
            return self._db.execute(sql, params).fetchall()

    def execute(self, sql: str, params: tuple[object, ...] = ()) -> int:
        """Ejecuta una orden; devuelve el id de la fila insertada o el número de filas cambiadas."""
        with self._lock:
            cur = self._db.execute(sql, params)
            return int((cur.lastrowid or 0) if sql.lstrip().upper().startswith("INSERT") else cur.rowcount)

    def new_conversation(self) -> int:
        with self._lock:
            cur = self._db.execute("INSERT INTO conversations (started_at) VALUES (?)", (_now(),))
            return int(cur.lastrowid or 0)

    def latest_conversation(self) -> int:
        """La conversación más reciente; si no hay ninguna, crea la primera."""
        with self._lock:
            row = self._db.execute("SELECT id FROM conversations ORDER BY id DESC LIMIT 1").fetchone()
        return int(row["id"]) if row else self.new_conversation()

    def add_messages(self, conversation_id: int, messages: list[ChatMessage]) -> None:
        """Guarda varios mensajes juntos: o se guardan todos, o ninguno."""
        now = _now()
        with self._lock:
            self._db.execute("BEGIN")
            try:
                self._db.executemany(
                    "INSERT INTO messages (conversation_id, role, content, created_at) VALUES (?, ?, ?, ?)",
                    [(conversation_id, m.role, m.content, now) for m in messages],
                )
            except Exception:
                self._db.execute("ROLLBACK")
                raise
            self._db.execute("COMMIT")

    def recent(self, conversation_id: int, limit: int) -> list[StoredMessage]:
        """Los últimos `limit` mensajes de la conversación, del más antiguo al más nuevo."""
        with self._lock:
            rows = self._db.execute(
                "SELECT * FROM (SELECT * FROM messages WHERE conversation_id = ? ORDER BY id DESC LIMIT ?)"
                " ORDER BY id",
                (conversation_id, limit),
            ).fetchall()
        return [_row(r) for r in rows]

    def search(self, text: str, limit: int = 10) -> list[StoredMessage]:
        """Búsqueda de texto en todo el historial (sin distinguir tildes ni mayúsculas)."""
        words = [w for w in text.replace('"', " ").split() if w]
        if not words:
            return []
        # Cada palabra entre comillas: así el texto del usuario nunca se interpreta como sintaxis FTS5.
        query = " ".join(f'"{w}"' for w in words)
        with self._lock:
            rows = self._db.execute(
                "SELECT m.* FROM messages_fts f JOIN messages m ON m.id = f.rowid"
                " WHERE messages_fts MATCH ? ORDER BY rank LIMIT ?",
                (query, limit),
            ).fetchall()
        return [_row(r) for r in rows]


def _row(r: sqlite3.Row) -> StoredMessage:
    return StoredMessage(r["id"], r["conversation_id"], r["role"], r["content"], r["created_at"])
