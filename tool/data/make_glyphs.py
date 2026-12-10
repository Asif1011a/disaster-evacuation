"""Make the letter shapes MapLibre needs to write street names with no internet.

Usage:
  python make_glyphs.py FONT.ttf "Font Name" OUT_FOLDER

Writes OUT_FOLDER/<Font Name>/0-255.pbf and 256-511.pbf. The app uses Roboto, which ships with
Flutter under the Apache 2.0 licence.
"""
import sys
from pathlib import Path

import freetype
import numpy as np

SIZE, BORDER, RADIUS, CUTOFF, SCALE = 24, 3, 8, 0.25, 4


def varint(n):
    out = bytearray()
    while True:
        out.append((n & 0x7F) | (0x80 if n > 0x7F else 0))
        n >>= 7
        if not n:
            return bytes(out)


def number(field, value):
    return varint(field << 3) + varint(value)


def signed(field, value):
    return number(field, (value << 1) ^ (value >> 31))


def data(field, value):
    return varint(field << 3 | 2) + varint(len(value)) + value


def edge_distance(inside):
    """Distance from every pixel to the nearest pixel of the other kind."""
    h, w = inside.shape
    ys, xs = np.mgrid[0:h, 0:w]
    result = np.full((h, w), 1e9)
    reach = RADIUS * SCALE
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            d = (dy * dy + dx * dx) ** 0.5
            if d == 0 or d > reach:
                continue
            y, x = ys + dy, xs + dx
            valid = (y >= 0) & (y < h) & (x >= 0) & (x < w)
            other = np.zeros((h, w), bool)
            other[valid] = inside[y[valid], x[valid]]
            result = np.where((other != inside) & (d < result), d, result)
    return np.where(inside, result, -result)


def glyph(face, code):
    face.set_pixel_sizes(0, SIZE)
    index = face.get_char_index(code)
    if not index:
        return None
    face.load_glyph(index, freetype.FT_LOAD_NO_HINTING)
    advance = round(face.glyph.linearHoriAdvance / 65536)
    face.set_pixel_sizes(0, SIZE * SCALE)
    face.load_glyph(index, freetype.FT_LOAD_RENDER | freetype.FT_LOAD_NO_HINTING)
    bitmap = face.glyph.bitmap
    if not bitmap.width:
        return number(1, code) + number(3, 0) + number(4, 0) + signed(5, 0) + signed(6, 0) + number(7, advance)
    raw = np.array(bitmap.buffer, np.uint8).reshape(bitmap.rows, bitmap.pitch)[:, :bitmap.width] > 127
    left, top = face.glyph.bitmap_left, face.glyph.bitmap_top
    x0, y1 = left // SCALE, -(-top // SCALE)
    width = -(-(left + bitmap.width) // SCALE) - x0
    height = y1 - (top - bitmap.rows) // SCALE
    big = np.zeros(((height + 2 * BORDER) * SCALE, (width + 2 * BORDER) * SCALE), bool)
    oy, ox = (y1 + BORDER) * SCALE - top, (BORDER - x0) * SCALE + left
    big[oy:oy + raw.shape[0], ox:ox + raw.shape[1]] = raw
    distance = edge_distance(big) / SCALE
    small = distance.reshape(height + 2 * BORDER, SCALE, width + 2 * BORDER, SCALE).mean(axis=(1, 3))
    pixels = np.clip(255 * (small / RADIUS + 1 - CUTOFF), 0, 255).astype(np.uint8)
    return (number(1, code) + data(2, pixels.tobytes()) + number(3, width) + number(4, height)
            + signed(5, x0) + signed(6, y1 - 25) + number(7, advance))


def main(font, name, out):
    face = freetype.Face(font)
    folder = Path(out) / name
    folder.mkdir(parents=True, exist_ok=True)
    for first in (0, 256):
        stack = data(1, name.encode()) + data(2, f'{first}-{first + 255}'.encode())
        for code in range(max(first, 32), first + 256):
            shape = glyph(face, code)
            if shape:
                stack += data(3, shape)
        path = folder / f'{first}-{first + 255}.pbf'
        path.write_bytes(data(1, stack))
        print(path, path.stat().st_size, 'bytes')


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
