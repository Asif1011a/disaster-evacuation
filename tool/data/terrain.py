"""Ground height from the open Terrain Tiles dataset (registry.opendata.aws/terrain-tiles)."""
import io
import math
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

URL = 'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'


class Terrain:
    def __init__(self, cache, zoom=11):
        self.cache, self.zoom, self.tiles = Path(cache), zoom, {}
        self.cache.mkdir(parents=True, exist_ok=True)

    def _tile(self, key):
        x, y = key
        path = self.cache / f'{self.zoom}_{x}_{y}.png'
        if not path.exists():
            for attempt in range(5):
                try:
                    with urllib.request.urlopen(URL.format(z=self.zoom, x=x, y=y), timeout=40) as reply:
                        path.write_bytes(reply.read())
                    break
                except (OSError, urllib.error.URLError):
                    if attempt == 4:
                        raise
        rgb = np.asarray(Image.open(io.BytesIO(path.read_bytes())).convert('RGB'), dtype=np.float32)
        return rgb[..., 0] * 256 + rgb[..., 1] + rgb[..., 2] / 256 - 32768

    def heights(self, lat, lon):
        """Height in metres for each point, smoothed between the four nearest readings."""
        lat, lon = np.asarray(lat, float), np.asarray(lon, float)
        n = 2 ** self.zoom * 256
        px = (lon + 180) / 360 * n - 0.5
        py = (1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * n - 0.5
        x0, y0 = np.floor(px).astype(np.int64), np.floor(py).astype(np.int64)
        need = {(int(a), int(b)) for dx in (0, 1) for dy in (0, 1)
                for a, b in np.unique(np.column_stack([(x0 + dx) >> 8, (y0 + dy) >> 8]), axis=0)} - self.tiles.keys()
        with ThreadPoolExecutor(8) as pool:
            for key, tile in zip(need, pool.map(self._tile, need)):
                self.tiles[key] = tile
        total = np.zeros(len(lat))
        for dx in (0, 1):
            for dy in (0, 1):
                x, y = x0 + dx, y0 + dy
                weight = (1 - abs(px - x)) * (1 - abs(py - y))
                tx, ty = x >> 8, y >> 8
                value = np.zeros(len(lat))
                for key in np.unique(np.column_stack([tx, ty]), axis=0):
                    here = (tx == key[0]) & (ty == key[1])
                    value[here] = self.tiles[int(key[0]), int(key[1])][y[here] & 255, x[here] & 255]
                total += weight * value
        return total
