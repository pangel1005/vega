"""Encender el PC desde Vega (Wake on LAN): qué tarjeta de red física tiene el PC y a qué difusión mandar.

El teléfono lo guarda mientras está conectado; con el PC apagado, manda el «paquete mágico» por el Wi-Fi
de casa (6 bytes 0xFF y la MAC 16 veces). Solo tarjetas físicas: ni VirtualBox, ni Hyper-V, ni VPN.
Hace falta que la tarjeta y la BIOS lo permitan (en la Realtek de este PC viene activado de serie).
"""

from __future__ import annotations

import ipaddress
import json
import logging
import re
import subprocess

log = logging.getLogger(__name__)

_NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
_MAC = re.compile(r"^([0-9A-F]{2}[-:]){5}[0-9A-F]{2}$", re.I)

# Las tarjetas físicas conectadas, con su IPv4 y su máscara (una consulta, al arrancar).
_QUERY = (
    "Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | ForEach-Object { "
    "$ip = Get-NetIPAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue "
    "| Select-Object -First 1; "
    "[pscustomobject]@{ mac = $_.MacAddress; ip = $ip.IPAddress; prefix = $ip.PrefixLength; "
    "wired = $_.MediaType -eq '802.3' } "
    "} | ConvertTo-Json -Compress"
)


def broadcast_of(ip: str, prefix: int) -> str:
    return str(ipaddress.IPv4Network(f"{ip}/{prefix}", strict=False).broadcast_address)


def parse_adapters(text: str) -> tuple[str, str] | None:
    """(MAC, difusión) de la mejor tarjeta: con cable antes que Wi-Fi (el Wi-Fi casi no despierta)."""
    try:
        data = json.loads(text) if text.strip() else []
    except ValueError:
        return None
    items = data if isinstance(data, list) else [data]
    found: list[tuple[bool, str, str]] = []
    for item in items:
        if not isinstance(item, dict):
            continue
        mac, ip, prefix = str(item.get("mac") or ""), item.get("ip"), item.get("prefix")
        if not _MAC.match(mac) or not ip or not isinstance(prefix, int):
            continue
        try:
            address = ipaddress.IPv4Address(ip)
        except ValueError:
            continue
        if not address.is_private or address.is_link_local:
            continue
        found.append((bool(item.get("wired")), mac.upper().replace("-", ":"), broadcast_of(ip, prefix)))
    if not found:
        return None
    found.sort(key=lambda f: not f[0])
    return found[0][1], found[0][2]


def detect() -> tuple[str, str] | None:
    """La MAC y la difusión de la red de casa, o None si no se sabe (no es Windows, sin red…)."""
    try:
        out = subprocess.run(
            ["powershell", "-NoProfile", "-Command", _QUERY],
            capture_output=True,
            text=True,
            timeout=20,
            creationflags=_NO_WINDOW,
        ).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    target = parse_adapters(out)
    if target is None:
        log.info("Encender por red: no encontré una tarjeta de red física conectada")
    return target
