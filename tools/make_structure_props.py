#!/usr/bin/env python3
"""Generate structure prop sprites for the cline_tasks_structures pack.

Creates 24 placeholder prop PNGs in assets/sprites/structures/:
statue_wellkeeper, statue_singer, statue_faceless, statue_durn_king,
candle, workbench, anvil, firepit, bedroll, bookshelf,
emblem_aldren, emblem_brisk, emblem_corvel, emblem_esmer, emblem_fenn,
emblem_galt, emblem_hesk, rune_glyph_0, rune_glyph_1, rune_glyph_2, rune_glyph_3

Run:  python3 tools/make_structure_props.py
Then run `godot --headless --import` to import them.
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites", "structures")

PROPS = [
    "statue_wellkeeper", "statue_singer", "statue_faceless", "statue_durn_king",
    "candle", "workbench", "anvil", "firepit", "bedroll", "bookshelf",
    "emblem_aldren", "emblem_brisk", "emblem_corvel", "emblem_esmer", "emblem_fenn",
    "emblem_galt", "emblem_hesk",
    "rune_glyph_0", "rune_glyph_1", "rune_glyph_2", "rune_glyph_3",
]

# Simple colored placeholder: 16x16 PNG with a distinct color per prop.
COLORS = {
    "statue_wellkeeper": (120, 100, 90),
    "statue_singer": (100, 120, 100),
    "statue_faceless": (100, 100, 120),
    "statue_durn_king": (120, 80, 80),
    "candle": (255, 220, 100),
    "workbench": (140, 100, 60),
    "anvil": (120, 120, 140),
    "firepit": (255, 80, 40),
    "bedroll": (100, 60, 80),
    "bookshelf": (80, 60, 40),
    "emblem_aldren": (200, 100, 100),
    "emblem_brisk": (100, 200, 100),
    "emblem_corvel": (100, 100, 200),
    "emblem_esmer": (200, 200, 100),
    "emblem_fenn": (200, 100, 200),
    "emblem_galt": (100, 200, 200),
    "emblem_hesk": (150, 150, 150),
    "rune_glyph_0": (200, 50, 50),
    "rune_glyph_1": (50, 200, 50),
    "rune_glyph_2": (50, 50, 200),
    "rune_glyph_3": (200, 200, 50),
}


def make_png(path, color):
    """Write a minimal 16x16 PNG (solid color)."""
    import struct
    import zlib

    w, h = 16, 16
    r, g, b = color
    # PNG signature
    sig = b"\x89PNG\r\n\x1a\n"
    # IHDR chunk
    ihdr_data = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    ihdr_crc = zlib.crc32(b"IHDR" + ihdr_data) & 0xFFFFFFFF
    ihdr = struct.pack(">I", 13) + b"IHDR" + ihdr_data + struct.pack(">I", ihdr_crc)
    # IDAT chunk (raw RGB rows, each preceded by filter byte 0)
    raw = b""
    for _ in range(h):
        raw += b"\x00" + bytes([r, g, b]) * w
    compressed = zlib.compress(raw)
    idat = struct.pack(">I", len(compressed)) + b"IDAT" + compressed + struct.pack(">I", zlib.crc32(b"IDAT" + compressed) & 0xFFFFFFFF)
    # IEND chunk
    iend = struct.pack(">I", 0) + b"IEND" + struct.pack(">I", zlib.crc32(b"IEND") & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(sig + ihdr + idat + iend)


os.makedirs(OUT, exist_ok=True)
for name in PROPS:
    color = COLORS.get(name, (128, 128, 128))
    path = os.path.join(OUT, name + ".png")
    make_png(path, color)
    print("Wrote %s" % path)

print("Generated %d prop sprites" % len(PROPS))
