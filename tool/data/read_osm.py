"""Step 1: read Tamil Nadu's roads and useful places from an OpenStreetMap extract.

Usage:
  python read_osm.py southern-zone.osm.pbf WORK_FOLDER

Get the extract from https://download.geofabrik.de/asia/india/ (OpenStreetMap, ODbL licence).
Everything is written to WORK_FOLDER so the later steps are quick to repeat.
"""
import json
import re
import sys
import time
from array import array
from pathlib import Path

import numpy as np
import osmium
import shapely
from osmium.filter import IdFilter, KeyFilter, TagFilter
from shapely.ops import polygonize, unary_union

SOUTH, WEST, NORTH, EAST = 7.9, 76.1, 13.7, 80.5

ROAD_CLASS = {
    'motorway': 0, 'trunk': 1, 'primary': 2, 'secondary': 3, 'tertiary': 4, 'unclassified': 5,
    'residential': 6, 'living_street': 7, 'service': 8, 'road': 5, 'track': 9, 'path': 10,
    'footway': 11, 'pedestrian': 11, 'cycleway': 10, 'steps': 12,
}
ROAD_CLASS.update({k + '_link': ROAD_CLASS[k] for k in ('motorway', 'trunk', 'primary', 'secondary', 'tertiary')})

FOOT, CAR, ONEWAY, TUNNEL, BRIDGE, FORD = 1, 2, 4, 8, 16, 32

GOVERNMENT = re.compile(r'\b(gov(t|ernment|\.)?|corporation|panchayat|municipal|pups|pums|ghss|ghs|union|district|taluk|adw|kallar)\b', re.I)
TOO_SMALL = re.compile(r'\b(kinder|nursery|play ?school|pre-?school|montessori|kids|tuition|tutorial|coaching|driving|dance|music|yoga|computer)\b', re.I)
SHELTER_NAME = re.compile(r'(cyclone|evacuation|relief|multi ?-?purpose).{0,20}(shelter|cent(re|er))', re.I)


def place_kind(t):
    """What this map feature is useful for in a disaster, or None."""
    name = t.get('name:en') or t.get('name') or ''
    amenity = t.get('amenity')
    if SHELTER_NAME.search(name) or (amenity == 'shelter' and t.get('shelter_type') in ('emergency', 'cyclone')):
        return 'shelter'
    if t.get('emergency') == 'assembly_point':
        return 'assembly'
    if amenity == 'hospital':
        return 'hospital'
    if amenity in ('clinic', 'doctors') and re.search(r'primary health|\bphc\b|\buphc\b', name, re.I):
        return 'hospital'
    if amenity == 'school':
        return None if TOO_SMALL.search(name) else 'school'
    if amenity in ('college', 'university'):
        return 'college'
    if amenity in ('community_centre', 'townhall', 'events_venue', 'conference_centre'):
        return 'hall'
    if amenity == 'police':
        return 'police'
    if amenity == 'fire_station':
        return 'fire'
    if t.get('leisure') in ('park', 'pitch', 'stadium', 'sports_centre') or t.get('landuse') == 'recreation_ground':
        return 'open'
    return None


def road_flags(t):
    cls = ROAD_CLASS.get(t.get('highway'))
    if cls is None or t.get('area') == 'yes':
        return None
    access = t.get('access')
    closed = access in ('no', 'private')
    foot = cls != 0 and t.get('foot') != 'no' and (not closed or t.get('foot') in ('yes', 'designated'))
    car = cls <= 9 and not closed and t.get('motor_vehicle') not in ('no', 'private') and t.get('motorcar') != 'no'
    if not (foot or car):
        return None
    flags = (FOOT if foot else 0) | (CAR if car else 0)
    if t.get('oneway') in ('yes', '1', 'true', '-1') or t.get('junction') == 'roundabout' or cls == 0:
        flags |= ONEWAY
    layer = t.get('layer') or '0'
    if t.get('tunnel') not in (None, 'no') or (layer.startswith('-') and t.get('bridge') in (None, 'no')):
        flags |= TUNNEL
    if t.get('bridge') not in (None, 'no'):
        flags |= BRIDGE
    if t.get('ford') not in (None, 'no') or t.get('flood_prone') == 'yes':
        flags |= FORD
    return cls, flags


def info(t, kind):
    name = t.get('name:en') or t.get('name') or ''
    phone = t.get('phone') or t.get('contact:phone') or ''
    return {
        'kind': kind, 'name': name.strip(), 'ta': (t.get('name:ta') or '').strip(),
        'phone': phone.split(';')[0].strip(),
        'gov': bool(GOVERNMENT.search(name)) or t.get('operator:type') in ('government', 'public'),
        'er': t.get('emergency') == 'yes',
    }


def main(pbf, work):
    work.mkdir(parents=True, exist_ok=True)
    start = time.time()

    def log(text):
        print(f'[{time.time() - start:5.0f}s] {text}', flush=True)

    # District boundaries, and places drawn as multi-part shapes.
    districts, boundary_ways, relation_places = {}, set(), {}
    for r in osmium.FileProcessor(pbf, osmium.osm.RELATION):
        if r.tags.get('boundary') == 'administrative' and r.tags.get('admin_level') == '5':
            members = [m.ref for m in r.members if m.type == 'w' and m.role in ('outer', '')]
            districts[r.id] = (r.tags.get('name:en') or r.tags.get('name') or '', r.tags.get('name:ta') or '', members)
            boundary_ways.update(members)
        else:
            kind = place_kind(r.tags)
            outer = [m.ref for m in r.members if m.type == 'w' and m.role == 'outer']
            if kind and outer:
                relation_places[outer[0]] = info(r.tags, kind)
    log(f'{len(districts)} districts in the extract')

    refs, offsets, classes, flags, name_ids = array('q'), array('q', [0]), bytearray(), bytearray(), array('i')
    names, lines, place_ways, coast = {'': 0}, {}, [], []
    for w in osmium.FileProcessor(pbf, osmium.osm.WAY):
        t = w.tags
        road = road_flags(t) if 'highway' in t else None
        if road:
            nodes = [n.ref for n in w.nodes]
            if len(nodes) > 1:
                if t.get('oneway') == '-1':
                    nodes.reverse()
                refs.extend(nodes)
                offsets.append(len(refs))
                classes.append(road[0])
                flags.append(road[1])
                label = t.get('name:en') or t.get('name') or t.get('ref') or ''
                name_ids.append(names.setdefault(label, len(names)))
        if w.id in boundary_ways:
            lines[w.id] = [n.ref for n in w.nodes]
        if t.get('natural') == 'coastline':
            coast.append([n.ref for n in w.nodes])
        kind = place_kind(t) if len(t) else None
        if kind:
            place_ways.append((info(t, kind), [n.ref for n in w.nodes]))
        if w.id in relation_places:
            place_ways.append((relation_places[w.id], [n.ref for n in w.nodes]))
    log(f'{len(classes)} roads, {len(place_ways)} places drawn as shapes')

    refs = np.frombuffer(refs, dtype=np.int64)
    extra = [r for group in (lines.values(), coast, (p[1] for p in place_ways)) for line in group for r in line]
    wanted = np.unique(np.concatenate([refs, np.array(extra, dtype=np.int64)]))
    ids, lat, lon = array('q'), array('i'), array('i')
    for n in osmium.FileProcessor(pbf, osmium.osm.NODE).with_filter(IdFilter(memoryview(wanted))):
        p = n.location
        if p.valid():
            la, lo = p.lat, p.lon
            if SOUTH <= la <= NORTH and WEST <= lo <= EAST:
                ids.append(n.id)
                lat.append(round(la * 1e6))
                lon.append(round(lo * 1e6))
    del wanted
    ids, lat, lon = np.frombuffer(ids, np.int64), np.frombuffer(lat, np.int32), np.frombuffer(lon, np.int32)
    log(f'{len(ids)} points inside the Tamil Nadu box')

    def locate(line):
        line = np.asarray(line, dtype=np.int64)
        i = np.searchsorted(ids, line)
        i[i == len(ids)] = 0
        return i[ids[i] == line]

    def coords(line):
        i = locate(line)
        return np.column_stack([lon[i], lat[i]]) / 1e6

    places = []
    for data, line in place_ways:
        xy = coords(line)
        if len(xy) < 3:
            continue
        x, y = (xy[:, 0] - xy[0, 0]) * 111320 * np.cos(np.radians(xy[0, 1])), (xy[:, 1] - xy[0, 1]) * 110540
        area = abs(np.dot(x, np.roll(y, 1)) - np.dot(y, np.roll(x, 1))) / 2
        places.append(data | {'lon': float(xy[:, 0].mean()), 'lat': float(xy[:, 1].mean()), 'area': int(area)})
    keys = osmium.FileProcessor(pbf, osmium.osm.NODE).with_filter(KeyFilter('amenity', 'emergency', 'leisure', 'name'))
    for n in keys:
        kind = place_kind(n.tags)
        if kind and kind != 'open' and SOUTH <= n.location.lat <= NORTH and WEST <= n.location.lon <= EAST:
            places.append(info(n.tags, kind) | {'lon': n.location.lon, 'lat': n.location.lat, 'area': 0})
    log(f'{len(places)} possible places')

    shapes = []
    for name, tamil, members in districts.values():
        parts = [shapely.LineString(c) for c in (coords(lines[m]) for m in members if m in lines) if len(c) > 1]
        if not parts:
            continue
        shape = unary_union(list(polygonize(unary_union(parts))))
        if not shape.is_empty:
            shapes.append({'name': name, 'ta': tamil, 'wkt': shapely.to_wkt(shape, rounding_precision=5)})
    (work / 'districts.json').write_text(json.dumps(shapes, ensure_ascii=False), encoding='utf-8')
    (work / 'places.json').write_text(json.dumps(places, ensure_ascii=False), encoding='utf-8')
    (work / 'names.json').write_text(json.dumps(list(names), ensure_ascii=False), encoding='utf-8')
    shore = [c.tolist() for c in map(coords, coast) if len(c) > 1]
    (work / 'coast.json').write_text(json.dumps(shore), encoding='utf-8')
    np.savez(work / 'roads.npz', ids=ids, lat=lat, lon=lon, refs=refs,
             offsets=np.frombuffer(offsets, np.int64), classes=np.frombuffer(classes, np.uint8),
             flags=np.frombuffer(flags, np.uint8), names=np.frombuffer(name_ids, np.int32))
    log(f'saved to {work}')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], Path(sys.argv[2]))
