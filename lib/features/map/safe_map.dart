import 'dart:async';
import 'dart:math';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/map/map_files.dart';
import 'package:disaster_evacuation_app/features/map/map_icons.dart';
import 'package:disaster_evacuation_app/features/map/map_layers.dart';
import 'package:disaster_evacuation_app/features/map/map_style.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/practice/practice.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:disaster_evacuation_app/features/sos/sos_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

typedef _Json = Map<String, dynamic>;

/// The offline map. It draws the user, danger areas, warnings, places, SOS messages and the route.
class SafeMap extends ConsumerStatefulWidget {
  const SafeMap({
    super.key,
    required this.start,
    this.zoom = 14.5,
    this.padding = EdgeInsets.zero,
    this.places = const [],
    this.goal,
    this.route,
    this.onPlace,
    this.onDanger,
    this.onHold,
    this.onTouched,
    this.onReady,
  });

  final GeoPoint start;
  final double zoom;

  /// Parts of the map covered by other things. The middle of what is left counts as the middle.
  final EdgeInsets padding;

  /// Places to mark. Only those near the middle of the screen are drawn.
  final List<Place> places;

  /// The place being travelled to.
  final GeoPoint? goal;
  final List<GeoPoint>? route;

  final void Function(Place place)? onPlace;
  final void Function(String id)? onDanger;
  final void Function(GeoPoint point)? onHold;

  /// Called when the user moves the map by hand.
  final VoidCallback? onTouched;

  /// Called when the map is on screen, also after it was made again for dark mode.
  final VoidCallback? onReady;

  @override
  ConsumerState<SafeMap> createState() => SafeMapState();
}

class SafeMapState extends ConsumerState<SafeMap> {
  MapLibreMapController? _map;
  var _ready = false, _drawn = false;
  bool? _dark;
  GeoPoint? _streetsAt, _placesAt;

  /// Areas with their own detailed map file, where small streets are already drawn.
  static const _detailed = [GeoBox(12.85, 80.10, 13.25, 80.35), GeoBox(10.20, 76.65, 11.40, 77.30)];

  /// The middle of the map on screen.
  GeoPoint get centre {
    final target = _map?.cameraPosition?.target;
    return target == null ? widget.start : GeoPoint(target.latitude, target.longitude);
  }

  /// A change of padding stops a movement that is under way, so each movement waits for it.
  Future<void> _move(CameraUpdate update, {int milliseconds = 600}) async {
    await WidgetsBinding.instance.endOfFrame;
    await _padded;
    if (mounted) await _map?.animateCamera(update, duration: Duration(milliseconds: milliseconds));
  }

  Future<void>? _padded;

  Future<void> goTo(GeoPoint p, {double? zoom}) =>
      _move(zoom == null ? CameraUpdate.newLatLng(_latLng(p)) : CameraUpdate.newLatLngZoom(_latLng(p), zoom));

  /// Puts the user at the bottom third of the screen, looking the way they are going.
  Future<void> follow(GeoPoint p, double bearing, {double zoom = 16.8}) => _move(
    CameraUpdate.newCameraPosition(
      CameraPosition(target: _latLng(p.move(70, bearing)), zoom: zoom, bearing: bearing, tilt: 35),
    ),
    milliseconds: 800,
  );

  /// Goes back to the user, with the map flat and north at the top.
  Future<void> level({double zoom = 15}) async {
    final p = ref.read(locationProvider).point;
    if (p == null) return;
    await _move(CameraUpdate.newCameraPosition(CameraPosition(target: _latLng(p), zoom: zoom)));
  }

  Future<void> showAll(List<GeoPoint> points) async {
    if (points.isEmpty) return;
    final box = GeoBox.around(points);
    await _move(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(southwest: LatLng(box.south, box.west), northeast: LatLng(box.north, box.east)),
        left: 48,
        right: 84, // Clear of the map buttons.
        top: 48,
        bottom: 48,
      ),
    );
  }

  @override
  void didUpdateWidget(SafeMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.route, widget.route) || oldWidget.goal != widget.goal) {
      _drawRoute();
      _drawPlaces();
    }
    if (!identical(oldWidget.places, widget.places)) _drawPlaces();
    if (oldWidget.padding != widget.padding) _padded = _map?.updateContentInsets(widget.padding);
  }

  Future<void> _styleLoaded() async {
    final map = _map;
    if (map == null) return;
    try {
      for (final MapEntry(:key, :value) in (await drawMapIcons()).entries) {
        await map.addImage(key, value, false, mapIconScale);
      }
      // The screen may have been closed, or the map made again in dark colours, in the meantime.
      if (!mounted || !identical(map, _map)) return;
      _ready = true;
      await map.updateContentInsets(widget.padding);
    } on PlatformException {
      return;
    }
    if (!mounted || !identical(map, _map)) return;
    _streetsAt = _placesAt = null;
    _drawMe(ref.read(locationProvider));
    _drawDanger(ref.read(dangerProvider));
    _drawAlerts();
    _drawSos(ref.read(sosProvider).heard);
    _drawRoute();
    _radarShown = false;
    unawaited(_drawRadar(ref.read(radarProvider).value));
    _settled();
    widget.onReady?.call();
  }

  /// Loads what is near the middle of the screen once the map stops moving.
  void _settled() {
    if (!_ready) return;
    final middle = centre, zoom = _map?.cameraPosition?.zoom ?? widget.zoom;
    if (_placesAt == null || _placesAt!.distanceTo(middle) > 12000) _drawPlaces();
    if (zoom >= 12.5 && (_streetsAt == null || _streetsAt!.distanceTo(middle) > 2000)) unawaited(_drawStreets(middle));
  }

  Future<void> _drawStreets(GeoPoint middle) async {
    _streetsAt = middle;
    if (_detailed.any((box) => box.contains(middle))) return;
    final streets = await ref.read(roadsProvider).streets(middle, 4500);
    if (!mounted || _streetsAt != middle) return;
    await _set('streets', [for (final s in streets) _feature(_line(s.line))]);
  }

  void _drawPlaces() {
    final middle = _placesAt = centre;
    _set('places', [
      if (widget.goal case final goal?) _feature(_dot(goal), {'icon': 'goal', 'order': -1}),
      for (final s in ref.read(settingsProvider).saved)
        _feature(_dot(s.point), {'icon': 'saved-${s.kind.name}', 'order': 0}),
      for (final (i, p) in widget.places.indexed)
        if (p.point != widget.goal &&
            (p.point.lat - middle.lat).abs() < 0.35 &&
            (p.point.lon - middle.lon).abs() < 0.35)
          _feature(_dot(p.point), {'icon': p.kind.name, 'order': _order(p), 'place': i}),
    ]);
  }

  /// Where signs overlap, the most useful place is drawn.
  static int _order(Place p) => switch (p.kind) {
    PlaceKind.shelter => 0,
    PlaceKind.hospital => p.emergencyRoom ? 1 : 3,
    PlaceKind.police || PlaceKind.fire => 2,
    _ => p.government ? 3 : 5,
  };

  var _radarShown = false;

  /// Rain radar pictures come from the internet, so this layer is added only when asked for.
  Future<void> _drawRadar(String? tiles) async {
    final map = _map;
    if (!_ready || map == null) return;
    try {
      if (_radarShown) {
        _radarShown = false;
        await map.removeLayer('radar');
        await map.removeSource('radar');
      }
      if (tiles == null) return;
      _radarShown = true;
      await map.addSource(
        'radar',
        RasterSourceProperties(tiles: [tiles], tileSize: 256, maxzoom: 7, attribution: 'Radar: RainViewer'),
      );
      await map.addRasterLayer(
        'radar',
        'radar',
        const RasterLayerProperties(rasterOpacity: 0.65),
        belowLayerId: 'borders',
      );
    } on PlatformException {
      // The map was closed while the radar was loading.
    }
  }

  /// The way by road, with dots from the user to the road and from the road to the door.
  void _drawRoute() {
    final here = ref.read(locationProvider), route = widget.route;
    if (route == null || route.length < 2) return unawaited(_set('route', const []));
    _set('route', [
      _feature(_line(route)),
      for (final (from, to) in [(here.exact ? here.point : null, route.first), (route.last, widget.goal)])
        if (from != null && to != null && from.distanceTo(to) > 12 && from.distanceTo(to) < 1500)
          _feature(_line([from, to]), {'gap': true}),
    ]);
  }

  void _drawMe(Whereabouts w) => _set('me', [
    if (w.point case final p? when w.exact) ...[
      if (w.accuracy > 15) _feature(_circle(p, min(w.accuracy, 2000))),
      _feature(_dot(p), {'heading': ?w.heading}),
    ],
  ]);

  void _drawDanger(List<DangerSpot> spots) => _set('danger', [
    for (final s in spots) _feature(_circle(s.centre, s.radius), {'danger': s.id}),
  ]);

  void _drawAlerts() {
    final alerts = [
      ...ref.read(alertsProvider).value?.active(DateTime.now()) ?? const <Alert>[],
      ?ref.read(practiceProvider)?.alert,
    ];
    _set('alerts', [
      for (final a in alerts)
        for (final s in a.shape ?? const <GeoShape>[])
          _feature(
            {
              'type': 'Polygon',
              'coordinates': [_ring(s.ring)],
            },
            {'colour': _hex(a.level.solid)},
          ),
    ]);
  }

  void _drawSos(List<HeardSos> heard) => _set('sos', [
    for (final h in heard)
      if (h.message.point case final p?) _feature(_dot(p)),
  ]);

  Future<void> _set(String source, List<_Json> features) async {
    if (!_ready) return;
    try {
      await _map?.setGeoJsonSource(source, {'type': 'FeatureCollection', 'features': features});
    } on PlatformException {
      // The map was closed or is loading a new style, which draws everything again.
    }
  }

  Future<void> _tapped(Point<double> at, LatLng _) async {
    final near = Rect.fromCircle(center: Offset(at.x, at.y), radius: 18);
    for (final (layer, key) in const [('places', 'place'), ('danger-fill', 'danger')]) {
      final found = await _map?.queryRenderedFeaturesInRect(near, [layer], null) ?? const [];
      for (final feature in found) {
        final value = ((feature as Map)['properties'] as Map?)?[key];
        if (!mounted || value == null) continue;
        if (key == 'place' && value is num && value < widget.places.length) {
          return widget.onPlace?.call(widget.places[value.toInt()]);
        }
        if (key == 'danger') return widget.onDanger?.call('$value');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(mapFilesProvider);
    ref.listen(locationProvider, (_, next) => _drawMe(next));
    ref.listen(dangerProvider, (_, next) => _drawDanger(next));
    ref.listen(alertsProvider, (_, _) => _drawAlerts());
    ref.listen(practiceProvider, (_, _) => _drawAlerts());
    ref.listen(sosProvider.select((s) => s.heard), (_, next) => _drawSos(next));
    ref.listen(radarProvider, (_, next) {
      if (!next.isLoading) _drawRadar(next.value);
    });
    ref.listen(settingsProvider.select((s) => s.saved), (_, _) => _drawPlaces());
    final dark = context.dark;
    if (_dark != dark) {
      // The map is made again in the other colours, so nothing is on it yet.
      _dark = dark;
      _map = null;
      _ready = _drawn = false;
    }
    return switch (files) {
      AsyncData(:final value) => Listener(
        onPointerMove: (e) {
          if (e.delta.distanceSquared > 4) widget.onTouched?.call();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            MapLibreMap(
              key: ValueKey(dark),
              styleString: mapStyle(value, dark: dark),
              initialCameraPosition: CameraPosition(target: _latLng(widget.start), zoom: widget.zoom),
              minMaxZoomPreference: const MinMaxZoomPreference(6, 18.5),
              trackCameraPosition: true,
              compassEnabled: false,
              rotateGesturesEnabled: true,
              tiltGesturesEnabled: false,
              attributionButtonPosition: AttributionButtonPosition.bottomLeft,
              attributionButtonMargins: Point(10, widget.padding.bottom + 10),
              onMapCreated: (map) => _map = map,
              onStyleLoadedCallback: _styleLoaded,
              onCameraIdle: _settled,
              onMapClick: _tapped,
              onMapLongClick: (_, at) => widget.onHold?.call(GeoPoint(at.latitude, at.longitude)),
              onMapIdle: () {
                if (!_drawn && mounted) setState(() => _drawn = true);
              },
            ),
            // Until the streets are drawn the map is all sea, which looks broken.
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _drawn ? 0 : 1,
                duration: const Duration(milliseconds: 350),
                child: ColoredBox(color: context.colours.ground),
              ),
            ),
          ],
        ),
      ),
      AsyncError(:final error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            '${tr('The map could not be opened. Free some space on the phone and restart SafeEvac.')}\n\n$error',
          ),
        ),
      ),
      _ => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(tr('Preparing the offline map'), style: context.text.bodyMedium),
          ],
        ),
      ),
    };
  }
}

LatLng _latLng(GeoPoint p) => LatLng(p.lat, p.lon);
List<double> _pair(GeoPoint p) => [p.lon, p.lat];
List<List<double>> _ring(List<GeoPoint> ring) => [
  for (final p in ring) _pair(p),
  if (ring.first != ring.last) _pair(ring.first),
];
_Json _dot(GeoPoint p) => {'type': 'Point', 'coordinates': _pair(p)};
_Json _line(List<GeoPoint> line) => {
  'type': 'LineString',
  'coordinates': [for (final p in line) _pair(p)],
};
_Json _circle(GeoPoint centre, double radius) => {
  'type': 'Polygon',
  'coordinates': [
    _ring([for (var b = 0; b < 360; b += 10) centre.move(radius, b.toDouble())]),
  ],
};
_Json _feature(_Json geometry, [_Json properties = const {}]) => {
  'type': 'Feature',
  'geometry': geometry,
  'properties': properties,
};

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
