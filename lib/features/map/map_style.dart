import 'dart:convert';

import 'package:disaster_evacuation_app/features/map/map_files.dart';

typedef _Layer = Map<String, Object>;

const _emptySource = {
  'type': 'geojson',
  'data': {'type': 'FeatureCollection', 'features': <Object>[]},
};

/// Changeable data drawn over the base map. SafeMap fills these in.
const liveSources = ['streets', 'alerts', 'danger', 'route', 'places', 'sos', 'me'];

/// A quiet, pale map, so that the route, danger areas and safe places stand out.
String mapStyle(MapFiles files, {required bool dark}) {
  final c = dark
      ? (
          sea: '#10283C',
          land: '#1A202A',
          green: '#1B2E27',
          building: '#232B37',
          road: '#38424F',
          big: '#5E5842',
          edge: '#12171F',
          text: '#C6CFDB',
          halo: '#11151C',
          border: '#5C677A',
        )
      : (
          sea: '#A8DAF5',
          land: '#F3F5F7',
          green: '#D3EED0',
          building: '#E5E9EE',
          road: '#FFFFFF',
          big: '#FFE08F',
          edge: '#D3D9E0',
          text: '#3A4352',
          halo: '#FFFFFF',
          border: '#8792A3',
        );

  List<Object> zoom(List<num> stops) => [
    'interpolate',
    ['exponential', 1.5],
    ['zoom'],
    ...stops,
  ];
  const polygon = ['==', ['geometry-type'], 'Polygon'];

  List<_Layer> base(String source, {double? minzoom}) {
    _Layer layer(String id, String from, String type, _Layer rest) => {
      'id': '$source-$id',
      'type': type,
      'source': source,
      'source-layer': from,
      'minzoom': ?minzoom,
      ...rest,
    };
    _Layer road(String id, List<String> kinds, String colour, List<num> widths, {String? under}) => layer(
      '$id${under == null ? '' : '-edge'}',
      'roads',
      'line',
      {
        'filter': ['in', ['get', 'kind'], ['literal', kinds]],
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': under ?? colour,
          'line-width': zoom([for (final (i, w) in widths.indexed) i.isOdd && under != null ? w + 1.6 : w]),
        },
      },
    );
    const minor = ['minor_road', 'other'], major = ['major_road', 'medium_road'], highway = ['highway'];
    const minorWidths = [12, 0.4, 14, 1.4, 17, 9], majorWidths = [8, 0.5, 12, 2, 17, 14], highWidths = [6, 0.7, 12, 3, 17, 18];
    return [
      layer('earth', 'earth', 'fill', {
        'filter': polygon,
        'paint': {'fill-color': c.land},
      }),
      layer('green', 'landuse', 'fill', {
        'filter': [
          'in',
          ['get', 'kind'],
          ['literal', ['park', 'forest', 'wood', 'nature_reserve', 'recreation_ground', 'pitch', 'grass', 'golf_course', 'national_park', 'protected_area', 'playground', 'garden']],
        ],
        'paint': {'fill-color': c.green},
      }),
      layer('water', 'water', 'fill', {
        'filter': polygon,
        'paint': {'fill-color': c.sea},
      }),
      layer('river', 'water', 'line', {
        'filter': ['==', ['geometry-type'], 'LineString'],
        'paint': {'line-color': c.sea, 'line-width': zoom([8, 0.5, 14, 2.5])},
      }),
      layer('buildings', 'buildings', 'fill', {
        'minzoom': 14,
        'filter': polygon,
        'paint': {'fill-color': c.building},
      }),
      road('minor', minor, c.road, minorWidths, under: c.edge),
      road('major', major, c.road, majorWidths, under: c.edge),
      road('highway', highway, c.big, highWidths, under: c.edge),
      road('minor', minor, c.road, minorWidths),
      road('major', major, c.road, majorWidths),
      road('highway', highway, c.big, highWidths),
    ];
  }

  // The labels have no Tamil letters yet, so use the English name wherever there is one.
  const name = ['coalesce', ['get', 'name:en'], ['case', ['has', 'script'], '', ['get', 'name']], ''];
  _Layer label(String id, String source, String from, _Layer rest, {double size = 13}) => {
    'id': id,
    'type': 'symbol',
    'source': source,
    'source-layer': from,
    'layout': {
      'text-field': name,
      'text-font': ['roboto'],
      'text-size': size,
      'text-max-width': 8,
      ...?rest['layout'] as _Layer?,
    },
    'paint': {'text-color': c.text, 'text-halo-color': c.halo, 'text-halo-width': 1.4},
    for (final MapEntry(:key, :value) in rest.entries)
      if (key != 'layout') key: value,
  };

  return jsonEncode({
    'version': 8,
    'glyphs': 'asset://flutter_assets/assets/glyphs/{fontstack}/{range}.pbf',
    'sources': {
      for (final MapEntry(key: name, value: path) in files.entries)
        name: {'type': 'vector', 'url': 'pmtiles://file://$path', 'attribution': '© OpenStreetMap contributors'},
      for (final id in liveSources) id: _emptySource,
    },
    'layers': [
      {
        'id': 'sea',
        'type': 'background',
        'paint': {'background-color': c.sea},
      },
      ...base('state'),
      // Small streets come from the same road data the routes use, so they exist everywhere.
      for (final edge in [true, false])
        {
          'id': edge ? 'streets-edge' : 'streets',
          'type': 'line',
          'source': 'streets',
          'minzoom': 12.5,
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': edge ? c.edge : c.road,
            'line-width': zoom(edge ? [12, 1, 14, 2.6, 17, 9] : [12, 0.4, 14, 1.2, 17, 7.4]),
          },
        },
      for (final area in files.keys)
        if (area != 'state') ...base(area, minzoom: 12.5),
      {
        'id': 'borders',
        'type': 'line',
        'source': 'state',
        'source-layer': 'boundaries',
        'paint': {'line-color': c.border, 'line-width': 1, 'line-dasharray': [3, 2], 'line-opacity': 0.6},
      },
      {
        'id': 'alerts-fill',
        'type': 'fill',
        'source': 'alerts',
        'paint': {'fill-color': ['get', 'colour'], 'fill-opacity': 0.14},
      },
      {
        'id': 'alerts-line',
        'type': 'line',
        'source': 'alerts',
        'paint': {'line-color': ['get', 'colour'], 'line-width': 2},
      },
      {
        'id': 'danger-fill',
        'type': 'fill',
        'source': 'danger',
        'paint': {'fill-color': '#E5263C', 'fill-opacity': 0.2},
      },
      {
        'id': 'danger-line',
        'type': 'line',
        'source': 'danger',
        'paint': {'line-color': '#E5263C', 'line-width': 2.5, 'line-dasharray': [2, 1]},
      },
      {
        'id': 'route-case',
        'type': 'line',
        'source': 'route',
        'filter': ['!', ['has', 'gap']],
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {'line-color': dark ? '#0B2A66' : '#FFFFFF', 'line-width': zoom([10, 7, 17, 17])},
      },
      {
        'id': 'route-gap',
        'type': 'line',
        'source': 'route',
        'filter': ['has', 'gap'],
        'layout': {'line-cap': 'round'},
        'paint': {'line-color': dark ? '#5B93FF' : '#1F5EFF', 'line-width': 6, 'line-dasharray': [0, 1.9]},
      },
      {
        'id': 'route-line',
        'type': 'line',
        'source': 'route',
        'filter': ['!', ['has', 'gap']],
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {'line-color': dark ? '#5B93FF' : '#1F5EFF', 'line-width': zoom([10, 4.5, 17, 11])},
      },
      for (final source in files.keys)
        label('$source-streets-names', source, 'roads', {
          'minzoom': source == 'state' ? 12 : 13.5,
          'layout': {'symbol-placement': 'line', 'text-size': 12, 'symbol-spacing': 320},
        }),
      label('towns', 'state', 'places', {
        'filter': ['in', ['get', 'kind'], ['literal', ['locality', 'neighbourhood', 'macrohood']]],
        'layout': {
          'text-size': zoom([6, 11, 10, 15, 14, 18]),
          'symbol-sort-key': ['-', 0, ['coalesce', ['get', 'population'], 0]],
          'text-padding': 8,
        },
      }),
      {
        'id': 'places',
        'type': 'symbol',
        'source': 'places',
        'layout': {
          'icon-image': ['get', 'icon'],
          'icon-size': zoom([9, 0.5, 13, 0.75, 16, 1]),
          'icon-anchor': ['case', ['==', ['get', 'icon'], 'goal'], 'bottom', 'center'],
          'icon-allow-overlap': ['step', ['zoom'], false, 14, true],
          'symbol-sort-key': ['get', 'order'],
          'icon-padding': 1,
        },
      },
      {
        'id': 'sos',
        'type': 'symbol',
        'source': 'sos',
        'layout': {'icon-image': 'sos', 'icon-allow-overlap': true},
      },
      {
        'id': 'me-area',
        'type': 'fill',
        'source': 'me',
        'filter': polygon,
        'paint': {'fill-color': '#1F5EFF', 'fill-opacity': 0.12},
      },
      {
        'id': 'me',
        'type': 'circle',
        'source': 'me',
        'filter': ['all', ['==', ['geometry-type'], 'Point'], ['!', ['has', 'heading']]],
        'paint': {
          'circle-radius': 8.5,
          'circle-color': '#1F5EFF',
          'circle-stroke-color': '#FFFFFF',
          'circle-stroke-width': 3,
        },
      },
      {
        'id': 'me-moving',
        'type': 'symbol',
        'source': 'me',
        'filter': ['has', 'heading'],
        'layout': {
          'icon-image': 'me',
          'icon-rotate': ['get', 'heading'],
          'icon-rotation-alignment': 'map',
          'icon-allow-overlap': true,
          'icon-ignore-placement': true,
        },
      },
    ],
  });
}
