"""Step 2: turn the raw places into the list the app ships with.

Usage:
  python make_places.py WORK_FOLDER OUT.json.gz

Adds the district, ground height and distance from the sea to every place in Tamil Nadu and Puducherry.
"""
import gzip
import json
import sys
from pathlib import Path

import numpy as np
import shapely

from terrain import Terrain

# The 38 districts of Tamil Nadu, plus Puducherry and Karaikal, which Tamil Nadu surrounds.
DISTRICTS = """Ariyalur Chengalpattu Chennai Coimbatore Cuddalore Dharmapuri Dindigul Erode Kallakurichi Kanchipuram
Kanniyakumari Karur Krishnagiri Madurai Mayiladuthurai Nagapattinam Namakkal Nilgiris Perambalur Pudukkottai
Ramanathapuram Ranipet Salem Sivaganga Tenkasi Thanjavur Theni Thoothukudi Tiruchirappalli Tirunelveli Tirupathur
Tiruppur Tiruvallur Tiruvannamalai Tiruvarur Vellore Viluppuram Virudhunagar Puducherry Karaikal""".split()
KINDS = ['shelter', 'school', 'college', 'hall', 'hospital', 'police', 'fire', 'open']


def key(name):
    """Spelling-proof key: Thiruvallur, Tiruvallur and 'Tiruvallur District' all match."""
    k = name.lower().replace('district', '').replace('the ', '').replace(' ', '')
    for a, b in (('th', 't'), ('oo', 'u'), ('ee', 'i'), ('zh', 'l'), ('pp', 'p'), ('tt', 't'), ('kk', 'k'), ('nn', 'n'), ('ll', 'l')):
        k = k.replace(a, b)
    return k


def load_districts(work):
    """District name -> (shape, Tamil name)."""
    known = {key(d): d for d in DISTRICTS}
    known[key('Kanyakumari')] = 'Kanniyakumari'
    known[key('Villupuram')] = 'Viluppuram'
    known[key('Tirupattur')] = 'Tirupathur'
    known[key('Sivagangai')] = 'Sivaganga'
    districts = {}
    for d in json.loads((work / 'districts.json').read_text(encoding='utf-8')):
        name = known.get(key(d['name']))
        if name:
            districts[name] = (shapely.from_wkt(d['wkt']), d['ta'])
    missing = sorted(set(DISTRICTS) - set(districts))
    if missing:
        sys.exit(f'Missing districts: {missing}')
    return districts


def tamil_nadu(work):
    """The shape of the whole state, including Puducherry and Karaikal."""
    return shapely.union_all([shapely.make_valid(shape) for shape, _ in load_districts(work).values()])


def main(work, out):
    districts = load_districts(work)
    raw = json.loads((work / 'places.json').read_text(encoding='utf-8'))
    for p in raw:
        if p['kind'] == 'assembly':              # a marked meeting point, not a building
            p.update(kind='open', name=p['name'] or 'Assembly point', area=max(p['area'], 4000))
    raw = [p for p in raw if p['kind'] != 'open' or p['area'] >= 4000]   # only open ground big enough to gather on
    lon, lat = np.array([p['lon'] for p in raw]), np.array([p['lat'] for p in raw])
    where = np.full(len(raw), -1)
    names = sorted(districts)
    for i, name in enumerate(names):
        where[shapely.contains_xy(districts[name][0], lon, lat)] = i
    keep = np.flatnonzero(where >= 0)

    # The same school is often mapped twice (a dot and an outline). Keep the one with more detail.
    detail = lambda i: (bool(raw[i]['name']), bool(raw[i]['phone']), raw[i]['area'])
    chosen, grid = [], {}
    for i in sorted(keep, key=detail, reverse=True):
        p = raw[i]
        cell = (round(lat[i] / 0.002), round(lon[i] / 0.002))
        near = [j for a in (-1, 0, 1) for b in (-1, 0, 1) for j in grid.get((cell[0] + a, cell[1] + b), ())
                if raw[j]['kind'] == p['kind'] and np.hypot(lat[i] - lat[j], (lon[i] - lon[j]) * 0.98) * 111000 < 150]
        if any(not p['name'] or raw[j]['name'].lower() == p['name'].lower() for j in near):
            continue
        grid.setdefault(cell, []).append(i)
        chosen.append(i)
    chosen = np.array(chosen)

    coast = shapely.MultiLineString([c for c in json.loads((work / 'coast.json').read_text())])
    scale = lambda g: shapely.transform(g, lambda c: c * [109.2, 110.6])     # degrees to kilometres near 11 N
    sea = shapely.distance(scale(shapely.points(lon[chosen], lat[chosen])), scale(coast))
    height = Terrain(work / 'terrain').heights(lat[chosen], lon[chosen])

    rows = []
    for i, h, s in sorted(zip(chosen, height, sea), key=lambda r: (where[r[0]], r[0])):
        p = raw[i]
        rows.append([KINDS.index(p['kind']), p['name'], p['ta'] if p['ta'] != p['name'] else '', round(lat[i], 5),
                     round(lon[i], 5), int(where[i]), round(float(h)), round(float(min(s, 999)), 1), p['phone'],
                     (1 if p['gov'] else 0) | (2 if p['er'] else 0)])
    document = {
        'source': 'OpenStreetMap contributors, ODbL', 'kinds': KINDS,
        'districts': [{'name': n, 'ta': districts[n][1],
                       'box': [round(v, 4) for v in districts[n][0].bounds],
                       'centre': [round(districts[n][0].representative_point().y, 4), round(districts[n][0].representative_point().x, 4)]}
                      for n in names],
        'places': rows,
    }
    blob = gzip.compress(json.dumps(document, ensure_ascii=False, separators=(',', ':')).encode('utf-8'), 9, mtime=0)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(blob)
    counts = {k: sum(r[0] == n for r in rows) for n, k in enumerate(KINDS)}
    print(f'{len(rows)} places, {len(blob) / 1e6:.2f} MB: {counts}')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(Path(sys.argv[1]), Path(sys.argv[2]))
