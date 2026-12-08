#!/usr/bin/env python3
"""Generate the six seamless PBR surface sets used by Skyline Arena.

Only the Python standard library is required. The generated maps are original
procedural assets and are released under CC0-1.0; see LICENSE-SCOPE.md.
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path


SIZE = 512
ROOT = Path(__file__).resolve().parents[1] / "assets" / "textures"
MATERIALS = {
    "concrete": (116, 125, 128),
    "metal": (75, 89, 96),
    "wood": (128, 83, 52),
    "asphalt": (66, 73, 76),
    "brick": (145, 77, 62),
    "grass": (65, 107, 66),
}


def _hash_grid(ix: int, iy: int, seed: int) -> float:
    value = (ix * 0x1F123BB5) ^ (iy * 0x5F356495) ^ (seed * 0x6C8E9CF5)
    value = (value ^ (value >> 13)) * 0x5BD1E995
    value = value ^ (value >> 15)
    return (value & 0xFFFFFFFF) / 0xFFFFFFFF


def _smooth(t: float) -> float:
    return t * t * (3.0 - 2.0 * t)


def _periodic_noise(x: int, y: int, seed: int, cells: int) -> float:
    cell = SIZE / cells
    gx, gy = x / cell, y / cell
    ix, iy = math.floor(gx), math.floor(gy)
    fx, fy = _smooth(gx - ix), _smooth(gy - iy)
    x0, x1 = ix % cells, (ix + 1) % cells
    y0, y1 = iy % cells, (iy + 1) % cells
    a = _hash_grid(x0, y0, seed) * (1.0 - fx) + _hash_grid(x1, y0, seed) * fx
    b = _hash_grid(x0, y1, seed) * (1.0 - fx) + _hash_grid(x1, y1, seed) * fx
    return a * (1.0 - fy) + b * fy


def _surface(kind: str, x: int, y: int) -> tuple[tuple[int, int, int], float, int]:
    fine = _periodic_noise(x, y, 101, 64)
    medium = _periodic_noise(x, y, 211, 24)
    broad = _periodic_noise(x, y, 307, 8)

    if kind == "concrete":
        height = 0.45 * fine + 0.35 * medium + 0.20 * broad
        value = (height - 0.5) * 32.0
        rough = 218 + int(35 * medium)
        color = tuple(max(0, min(255, c + int(value))) for c in MATERIALS[kind])
    elif kind == "metal":
        grain = 0.5 + 0.5 * math.sin(2.0 * math.pi * (y / 4.0 + 0.12 * math.sin(2.0 * math.pi * x / 128.0)))
        height = 0.58 * fine + 0.25 * medium + 0.17 * grain
        value = (height - 0.5) * 20.0
        rough = 92 + int(93 * fine)
        color = tuple(max(0, min(255, c + int(value))) for c in MATERIALS[kind])
    elif kind == "wood":
        grain = 0.5 + 0.5 * math.sin(2.0 * math.pi * (y / 16.0 + 0.32 * math.sin(2.0 * math.pi * x / 256.0) + 0.06 * fine))
        height = 0.40 * fine + 0.24 * medium + 0.36 * grain
        value = (height - 0.5) * 42.0
        rough = 160 + int(77 * (0.45 * fine + 0.55 * grain))
        color = tuple(max(0, min(255, c + int(value))) for c in MATERIALS[kind])
    elif kind == "asphalt":
        height = 0.70 * fine + 0.25 * medium + 0.05 * broad
        value = (height - 0.5) * 40.0
        rough = 220 + int(34 * medium)
        color = tuple(max(0, min(255, c + int(value))) for c in MATERIALS[kind])
    elif kind == "brick":
        row = y // 64
        # Keep the first and last tile rows aligned at the vertical repeat seam.
        offset = 64 if row % 2 and row < (SIZE // 64) - 1 else 0
        local_x = (x + offset) % 128
        local_y = y % 64
        horizontal_mortar = local_y < 2 or local_y >= 62
        mortar = local_x < 4 or horizontal_mortar
        height = 0.46 * fine + 0.36 * medium + 0.18 * broad
        if mortar:
            color = (91, 91, 87)
            height *= 0.34
            rough = 248
        else:
            value = (height - 0.5) * 34.0
            color = tuple(max(0, min(255, c + int(value))) for c in MATERIALS[kind])
            rough = 198 + int(48 * medium)
    else:  # grass
        blade = 0.5 + 0.5 * math.sin(2.0 * math.pi * (x / 16.0 + 0.18 * medium))
        height = 0.46 * fine + 0.30 * medium + 0.24 * blade
        value = (height - 0.5) * 46.0
        rough = 232 + int(23 * fine)
        color = tuple(max(0, min(255, c + int(value))) for c in MATERIALS[kind])

    return color, height, max(0, min(255, rough))


def _png_chunk(kind: bytes, data: bytes) -> bytes:
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def _write_png(path: Path, width: int, height: int, color_type: int, rows: list[bytes]) -> None:
    header = struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0)
    raw = b"".join(b"\x00" + row for row in rows)
    data = b"\x89PNG\r\n\x1a\n"
    data += _png_chunk(b"IHDR", header)
    data += _png_chunk(b"IDAT", zlib.compress(raw, level=9))
    data += _png_chunk(b"IEND", b"")
    path.write_bytes(data)


def generate(kind: str) -> None:
    colors: list[tuple[int, int, int]] = []
    heights: list[float] = []
    roughness: list[int] = []
    for y in range(SIZE):
        for x in range(SIZE):
            color, height, rough = _surface(kind, x, y)
            colors.append(color)
            heights.append(height)
            roughness.append(rough)

    albedo_rows: list[bytes] = []
    normal_rows: list[bytes] = []
    rough_rows: list[bytes] = []
    for y in range(SIZE):
        albedo_row = bytearray()
        normal_row = bytearray()
        rough_row = bytearray()
        for x in range(SIZE):
            idx = y * SIZE + x
            albedo_row.extend(colors[idx])
            rough_row.append(roughness[idx])

            left = heights[y * SIZE + ((x - 1) % SIZE)]
            right = heights[y * SIZE + ((x + 1) % SIZE)]
            up = heights[((y - 1) % SIZE) * SIZE + x]
            down = heights[((y + 1) % SIZE) * SIZE + x]
            nx = -(right - left) * 3.0
            ny = -(down - up) * 3.0
            nz = 1.0
            length = math.sqrt(nx * nx + ny * ny + nz * nz)
            normal_row.extend((
                int((nx / length * 0.5 + 0.5) * 255),
                int((ny / length * 0.5 + 0.5) * 255),
                int((nz / length * 0.5 + 0.5) * 255),
            ))
        albedo_rows.append(bytes(albedo_row))
        normal_rows.append(bytes(normal_row))
        rough_rows.append(bytes(rough_row))

    _write_png(ROOT / f"{kind}_albedo.png", SIZE, SIZE, 2, albedo_rows)
    _write_png(ROOT / f"{kind}_normal.png", SIZE, SIZE, 2, normal_rows)
    _write_png(ROOT / f"{kind}_rough.png", SIZE, SIZE, 0, rough_rows)


def main() -> None:
    ROOT.mkdir(parents=True, exist_ok=True)
    for name in MATERIALS:
        generate(name)
        print(f"generated {name}: 3 seamless 512x512 PNG maps")


if __name__ == "__main__":
    main()
