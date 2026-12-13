"""Step 3: build the offline road network for the whole state.

Usage:
  python make_roads.py WORK_FOLDER OUT_FOLDER

The state is cut into squares of half a degree (about 55 km). Each road belongs to the square it starts in, so
nothing is stored twice. The app joins the squares around the user back together: a junction on the edge has
exactly the same position in both files.

Each file is gzip-compressed. Inside (little-endian), read by lib/features/routing/road_graph.dart:
  header   'SER2', then node, road, shape point and name-byte counts (uint32 each)
  nodes    latitude*1e6 int32[], longitude*1e6 int32[], ground height in metres int16[] (padded to 4 bytes)
  roads    from uint32[], to uint32[], metres float32[], name offset uint32[], first shape point uint32[count+1],
           class uint8[], flags uint8[] (both padded to 4 bytes)
  shapes   latitude*1e6 int32[], longitude*1e6 int32[]
  names    for each name: length uint8, then UTF-8 text
"""
import gzip
import json
import struct
import sys
from pathlib import Path

import numpy as np
import shapely
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

from make_places import tamil_nadu
from terrain import Terrain

MIN_NETWORK = 400      # drop scraps of road that are not connected to the rest
CELL = 500_000         # square size in millionths of a degree


def pad(blob):
    return blob + b'\0' * (-len(blob) % 4)


def simplify(lat, lon, keep, metres=2.5):
    """Marks shape points that barely bend the line, so they can be dropped. Junctions always stay."""
    y, x = lat / 1e6 * 111195, lon / 1e6 * 109000
    stay = np.ones(len(lat), bool)
    for _ in range(3):
        i = np.flatnonzero(stay)
        a, b, c = i[:-2], i[1:-1], i[2:]
        dx, dy = x[c] - x[a], y[c] - y[a]
        length = np.hypot(dx, dy)
        off = np.abs((x[b] - x[a]) * dy - (y[b] - y[a]) * dx) / np.maximum(length, 1e-9)
        drop = (off < metres) & (length > 1) & ~keep[b]
        drop[1::2] = False                       # never two neighbours at once
        stay[b[drop]] = False
    return stay


def main(work, out):
    d = np.load(work / 'roads.npz')
    ids, lat, lon, refs, offsets = d['ids'], d['lat'], d['lon'], d['refs'], d['offsets']
    labels = json.loads((work / 'names.json').read_text(encoding='utf-8'))

    # Points in Tamil Nadu, with a margin so routes near the border are not cut off.
    state = tamil_nadu(work).simplify(0.004).buffer(0.06)
    shapely.prepare(state)
    inside = np.zeros(len(ids), bool)
    for i in range(0, len(ids), 1_000_000):
        s = slice(i, i + 1_000_000)
        inside[s] = shapely.contains_xy(state, lon[s] / 1e6, lat[s] / 1e6)
    at = np.searchsorted(ids, refs)
    at[at == len(ids)] = 0
    ok = (ids[at] == refs) & inside[at]
    way = np.repeat(np.arange(len(offsets) - 1), np.diff(offsets))
    del ids, refs, inside

    # Break each way into stretches that stay inside, and drop stretches of one point.
    at, way, gap = at[ok], way[ok], np.flatnonzero(ok)
    first = np.ones(len(at), bool)
    first[1:] = (way[1:] != way[:-1]) | (np.diff(gap) != 1)
    stretch = np.cumsum(first) - 1
    real = np.bincount(stretch)[stretch] > 1
    at, way, first, stretch = at[real], way[real], first[real], stretch[real]
    last = np.append(first[1:], True)
    del gap, ok

    # A junction is any point used more than once, or the end of a stretch.
    times = np.bincount(at, minlength=len(lat))
    cut = (times[at] > 1) | first | last
    stay = simplify(lat[at], lon[at], cut)
    at, way, stretch, cut = at[stay], way[stay], stretch[stay], cut[stay]

    y, x = lat[at] / 1e6 * 111194.93, lon[at] / 1e6 * 111194.93 * np.cos(np.radians(lat[at] / 1e6))
    along = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))])
    cuts = np.flatnonzero(cut)
    same = stretch[cuts[1:]] == stretch[cuts[:-1]]
    i, j = cuts[:-1][same], cuts[1:][same]
    start, end, way, metres = at[i], at[j], way[i], along[j] - along[i]

    # Keep only well-connected networks, so a route never begins on an isolated scrap of road.
    nodes, code = np.unique(np.concatenate([start, end]), return_inverse=True)
    a, b = code[:len(start)], code[len(start):]
    _, group = connected_components(coo_matrix((np.ones(len(a), np.int8), (a, b)), (len(nodes),) * 2), directed=False)
    good = np.flatnonzero(np.bincount(group)[group[a]] >= MIN_NETWORK)
    i, j, start, end, way, metres = i[good], j[good], start[good], end[good], way[good], metres[good]
    print(f'{len(nodes)} junctions, {len(start)} roads, {metres.sum() / 1000:.0f} km', flush=True)

    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob('*.roads'):
        old.unlink()
    terrain = Terrain(work / 'terrain')
    cell = lat[start] // CELL * 1000 + lon[start] // CELL
    total = 0
    for c in np.unique(cell):
        r = np.flatnonzero(cell == c)
        nodes, code = np.unique(np.concatenate([start[r], end[r]]), return_inverse=True)
        inner = j[r] - i[r] - 1
        shape_at = np.concatenate([[0], np.cumsum(inner)])
        points = at[np.repeat(i[r] + 1 - shape_at[:-1], inner) + np.arange(shape_at[-1])]
        height = np.round(terrain.heights(lat[nodes] / 1e6, lon[nodes] / 1e6)).astype('<i2')
        text, where = bytearray(b'\0'), {0: 0}
        for n in np.unique(d_names := d['names'][way[r]]):
            if n:
                raw = labels[n].encode('utf-8')[:240].decode('utf-8', 'ignore').encode('utf-8')
                where[n] = len(text)
                text += bytes([len(raw)]) + raw
        blob = b''.join([
            struct.pack('<4sIIII', b'SER2', len(nodes), len(r), len(points), len(pad(bytes(text)))),
            lat[nodes].astype('<i4').tobytes(), lon[nodes].astype('<i4').tobytes(), pad(height.tobytes()),
            code[:len(r)].astype('<u4').tobytes(), code[len(r):].astype('<u4').tobytes(), metres[r].astype('<f4').tobytes(),
            np.array([where[n] for n in d_names], '<u4').tobytes(), shape_at.astype('<u4').tobytes(),
            pad(d['classes'][way[r]].tobytes()), pad(d['flags'][way[r]].tobytes()),
            lat[points].astype('<i4').tobytes(), lon[points].astype('<i4').tobytes(), pad(bytes(text)),
        ])
        small = gzip.compress(blob, 9, mtime=0)
        total += len(small)
        (out / f'{c // 1000}_{c % 1000}.roads').write_bytes(small)
        print(f'{c // 1000}_{c % 1000}: {len(nodes)} junctions, {len(r)} roads, {metres[r].sum() / 1000:.0f} km, '
              f'{len(blob) / 1e6:.1f} MB, {len(small) / 1e6:.2f} MB packed', flush=True)
    print(f'{total / 1e6:.1f} MB in all')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(Path(sys.argv[1]), Path(sys.argv[2]))
