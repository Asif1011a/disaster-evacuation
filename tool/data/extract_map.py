"""Cut one area out of a large hosted PMTiles map, downloading only the tiles it needs.

Usage:
  python extract_map.py SOURCE_URL OUT.pmtiles SOUTH WEST NORTH EAST [MAX_ZOOM [WORK_FOLDER]]

With a WORK_FOLDER (from read_osm.py), close-up tiles outside Tamil Nadu are left out.

The default source (https://build.protomaps.com) is OpenStreetMap data, so the app must
credit "OpenStreetMap contributors".
"""
import gzip
import json
import math
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from pmtiles.tile import Compression, TileType, deserialize_directory, deserialize_header, find_tile, zxy_to_tileid
from pmtiles.writer import Writer

MAX_GAP = 64 * 1024        # join downloads that are closer together than this
MAX_CHUNK = 8 * 1024 * 1024


def fetch(url, offset, length):
    for attempt in range(5):
        try:
            request = urllib.request.Request(url, headers={
                'Range': f'bytes={offset}-{offset + length - 1}',
                'User-Agent': 'map-extract/1.0',
            })
            with urllib.request.urlopen(request, timeout=60) as reply:
                data = reply.read()
            if len(data) == length:
                return data
        except OSError:
            if attempt == 4:
                raise
        time.sleep(2 ** attempt)
    raise OSError(f'Incomplete download at {offset}')


def tile_xy(lat, lon, z):
    n = 2 ** z
    r = math.radians(lat)
    x = int((lon + 180) / 360 * n)
    y = int((1 - math.asinh(math.tan(r)) / math.pi) / 2 * n)
    return min(max(x, 0), n - 1), min(max(y, 0), n - 1)


def tile_box(x, y, z):
    n = 2 ** z
    lat = lambda row: math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * row / n))))
    return x / n * 360 - 180, lat(y + 1), (x + 1) / n * 360 - 180, lat(y)


def main(url, out, south, west, north, east, max_zoom=14, work=None):
    state = None
    if work:
        import shapely
        from make_places import tamil_nadu
        state = tamil_nadu(work).simplify(0.004).buffer(0.03)
        shapely.prepare(state)
    header = deserialize_header(fetch(url, 0, 127))
    if header['internal_compression'] != Compression.GZIP:
        sys.exit('Unsupported map file: directories are not gzip-compressed')
    max_zoom = min(max_zoom, header['max_zoom'])
    directories = {}

    def directory(offset, length):
        if (offset, length) not in directories:
            directories[offset, length] = deserialize_directory(fetch(url, offset, length))
        return directories[offset, length]

    def locate(tile_id):
        entries = directory(header['root_offset'], header['root_length'])
        for _ in range(4):
            entry = find_tile(entries, tile_id)
            if entry is None:
                return None
            if entry.run_length > 0:
                return header['tile_data_offset'] + entry.offset, entry.length
            entries = directory(header['leaf_directory_offset'] + entry.offset, entry.length)
        return None

    wanted = {}
    for z in range(max_zoom + 1):
        x0, y0 = tile_xy(north, west, z)
        x1, y1 = tile_xy(south, east, z)
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                if state is not None and z >= 10 and not state.intersects(shapely.box(*tile_box(x, y, z))):
                    continue
                tile_id = zxy_to_tileid(z, x, y)
                place = locate(tile_id)
                if place:
                    wanted[tile_id] = place

    chunks = []
    for offset, length in sorted(set(wanted.values())):
        if chunks and offset - chunks[-1][1] <= MAX_GAP and offset + length - chunks[-1][0] <= MAX_CHUNK:
            chunks[-1][1] = max(chunks[-1][1], offset + length)
        else:
            chunks.append([offset, offset + length])
    with ThreadPoolExecutor(4) as pool:
        blobs = list(pool.map(lambda c: fetch(url, c[0], c[1] - c[0]), chunks))
    tiles = {}
    for (start, end), blob in zip(chunks, blobs):
        for offset, length in set(wanted.values()):
            if start <= offset and offset + length <= end:
                tiles[offset, length] = blob[offset - start:offset - start + length]

    metadata = json.loads(gzip.decompress(fetch(url, header['metadata_offset'], header['metadata_length'])))
    with open(out, 'wb') as f:
        writer = Writer(f)
        for tile_id in sorted(wanted):
            writer.write_tile(tile_id, tiles[wanted[tile_id]])
        writer.finalize({
            'tile_type': TileType.MVT,
            'tile_compression': header['tile_compression'],
            'min_zoom': 0,
            'max_zoom': max_zoom,
            'min_lon_e7': int(west * 1e7), 'min_lat_e7': int(south * 1e7),
            'max_lon_e7': int(east * 1e7), 'max_lat_e7': int(north * 1e7),
            'center_zoom': min(11, max_zoom),
            'center_lon_e7': int((west + east) / 2 * 1e7),
            'center_lat_e7': int((south + north) / 2 * 1e7),
        }, metadata)
    print(f'{len(wanted)} tiles written to {out}')


if __name__ == '__main__':
    if len(sys.argv) not in (7, 8, 9):
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2], *map(float, sys.argv[3:7]), *map(int, sys.argv[7:8]), *map(Path, sys.argv[8:9]))
