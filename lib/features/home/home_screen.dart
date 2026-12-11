import 'dart:async';
import 'dart:math';

import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_screen.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/home/choose_panel.dart';
import 'package:disaster_evacuation_app/features/home/home_sheet.dart';
import 'package:disaster_evacuation_app/features/home/location_sheet.dart';
import 'package:disaster_evacuation_app/features/journey/journey.dart';
import 'package:disaster_evacuation_app/features/journey/journey_panels.dart';
import 'package:disaster_evacuation_app/features/location/fix_location.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/map/map_layers.dart';
import 'package:disaster_evacuation_app/features/map/safe_map.dart';
import 'package:disaster_evacuation_app/features/places/place_sheet.dart';
import 'package:disaster_evacuation_app/features/places/report_screen.dart';
import 'package:disaster_evacuation_app/features/places/search_screen.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/weather/day_risk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The map, with one of three things on it: the home sheet, a choice of safe places, or live directions.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _tamilNadu = GeoPoint(10.9, 78.4);

  final _map = GlobalKey<SafeMapState>();
  final _sheet = DraggableScrollableController();
  var _following = true;

  /// Whether the map already shows where the user is, or they moved it themselves.
  var _placed = false;
  double _bearing = 0;

  void _follow() {
    final journey = ref.read(journeyProvider), where = ref.read(locationProvider);
    if (!_following || where.point == null || journey?.status != JourneyStatus.going) return;
    final progress = journey!.progress;
    // Along the route rather than the compass, which swings about when standing still.
    if (progress != null && progress.next.point.distanceTo(progress.point) > 8) {
      _bearing = progress.point.bearingTo(progress.next.point);
    }
    if (where.heading != null) _bearing = where.heading!;
    _map.currentState?.follow(where.point!, _bearing, zoom: journey.mode == TravelMode.walk ? 17 : 15.8);
  }

  /// Shows everything between the user and where they are going.
  void _showRoute(RoutePlan? plan, GeoPoint? goal) {
    final here = ref.read(locationProvider).point;
    _map.currentState?.showAll([?here, ...?plan?.points, ?goal]);
  }

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  Future<void> _findMe() async {
    await fixLocation(context, ref);
    final where = ref.read(locationProvider);
    if (where.point != null) await _map.currentState?.goTo(where.point!, zoom: where.exact ? 15.5 : 12);
  }

  @override
  Widget build(BuildContext context) {
    final journey = ref.watch(journeyProvider), choice = ref.watch(choiceProvider);
    final start = ref.read(locationProvider).point;
    final top = MediaQuery.paddingOf(context).top, scale = MediaQuery.textScalerOf(context).scale(1);
    final going = journey != null, choosing = !going && choice != null;
    final picked = choosing ? ref.watch(pickedProvider) : null;
    final preview = choosing ? ref.watch(previewProvider).value : null;
    final options = choosing ? ref.watch(choicePlanProvider).value?.options ?? const [] : const [];

    ref.listen(locationProvider.select((l) => (l.point, l.heading)), (before, next) {
      if (going) return _follow();
      final moved = before?.$1 == null || next.$1 == null || before!.$1!.distanceTo(next.$1!) > 1500;
      // Go to the user the first time they are found, but not on every small movement.
      if ((moved || !_placed) && next.$1 != null && !choosing) {
        _placed = true;
        _map.currentState?.goTo(next.$1!, zoom: ref.read(locationProvider).exact ? 15 : 12);
      }
    });
    ref.listen(previewProvider, (_, next) {
      if (going || ref.read(choiceProvider) == null || ref.read(pickedProvider) == null) return;
      if (next.hasValue && !next.isLoading) _showRoute(next.value, ref.read(pickedProvider)?.place.point);
    });
    ref.listen(journeyProvider.select((j) => j?.plan), (_, plan) {
      if (plan == null) return;
      setState(() => _following = true);
      _follow();
    });
    ref.listen(journeyProvider.select((j) => j?.status), (_, status) {
      switch (status) {
        case null:
          _map.currentState?.level();
        case JourneyStatus.arrived:
          _map.currentState?.level(zoom: 17);
        case JourneyStatus.directionOnly || JourneyStatus.noSafeWay:
          _showRoute(null, ref.read(journeyProvider)?.place.point);
        case JourneyStatus.finding || JourneyStatus.going:
          break;
      }
    });
    ref.listen(choiceProvider.select((c) => c == null), (_, closed) {
      if (closed && ref.read(journeyProvider) == null) _map.currentState?.level();
    });
    ref.listen(radarProvider, (before, next) {
      // Rain clouds are far bigger than streets, so show the whole region.
      if (next.value != null && before?.value == null) {
        _map.currentState?.goTo(ref.read(locationProvider).point ?? _tamilNadu, zoom: 6.6);
      }
    });
    ref.listen(mapAgainProvider, (_, _) {
      if (_sheet.isAttached) _sheet.reset();
      _map.currentState?.level();
    });

    final List<GeoPoint>? route = going
        ? journey.plan?.points ??
              (journey.status == JourneyStatus.directionOnly && start != null ? [start, journey.place.point] : null)
        : preview?.points;

    return PopScope(
      canPop: !going && !choosing,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        going ? confirmEnd(context, ref) : ref.read(choiceProvider.notifier).close();
      },
      child: LayoutBuilder(
        builder: (context, box) {
          final double sheet = going
              ? 190 * min(scale, 1.4)
              : choosing
              ? box.maxHeight * 0.5
              : 252 * min(scale, 1.4);
          return Stack(
            children: [
              SafeMap(
                key: _map,
                start: start ?? _tamilNadu,
                zoom: start == null ? 6.6 : 14.5,
                padding: EdgeInsets.only(top: top + (going ? 130 : 84), bottom: sheet),
                places: going
                    ? const []
                    : choosing
                    ? [for (final o in options.take(8)) o.place]
                    : ref.watch(shownPlacesProvider),
                goal: going ? journey.place.point : picked?.place.point,
                route: route,
                onPlace: (place) =>
                    choosing ? ref.read(choiceProvider.notifier).pick(place) : showPlace(context, place),
                onDanger: going ? null : (id) => showDanger(context, id),
                onHold: going || choosing ? null : (at) => openReport(context, at),
                // The phone can switch to dark mode in the middle of a journey.
                onReady: () {
                  if (ref.read(journeyProvider) != null) {
                    _follow();
                  } else if (ref.read(choiceProvider) != null) {
                    _showRoute(ref.read(previewProvider).value, ref.read(pickedProvider)?.place.point);
                  }
                },
                onTouched: () {
                  _placed = true;
                  if (going && _following) setState(() => _following = false);
                },
              ),
              if (going)
                Positioned(top: top + 10, left: 12, right: 12, child: DirectionBanner(journey))
              else if (choosing)
                Positioned(top: top + 10, left: 12, right: 12, child: ChooseHeader(choice.hazard))
              else
                Positioned(top: top + 10, left: 12, right: 12, child: const _TopCard()),
              Positioned(
                right: 12,
                bottom: sheet + 12,
                child: Column(
                  children: [
                    if (going) ...[
                      MapButton(
                        icon: Icons.zoom_out_map_rounded,
                        label: 'See the whole route',
                        onTap: () {
                          setState(() => _following = false);
                          _showRoute(journey.plan, journey.place.point);
                        },
                      ),
                      if (!_following)
                        MapButton(
                          icon: Icons.navigation_rounded,
                          label: 'Follow me',
                          on: true,
                          onTap: () {
                            setState(() => _following = true);
                            _follow();
                          },
                        ),
                    ] else if (!choosing) ...[
                      MapButton(
                        icon: Icons.search_rounded,
                        label: 'Search places',
                        onTap: () => push<void>(context, const SearchScreen()),
                      ),
                      MapButton(icon: Icons.layers_rounded, label: 'Show on the map', onTap: () => showLayers(context)),
                      MapButton(icon: Icons.my_location_rounded, label: 'Show where I am', onTap: _findMe),
                    ],
                  ],
                ),
              ),
              if (going)
                Positioned(left: 0, right: 0, bottom: 0, child: JourneyControls(journey))
              else if (choosing)
                ChooseSheet(
                  key: ValueKey(choice.hazard),
                  start: sheet,
                  highest: box.maxHeight - top - 78 * min(scale, 1.4),
                )
              else
                HomeSheet(controller: _sheet, start: sheet, highest: box.maxHeight - top - 92 * min(scale, 1.4)),
            ],
          );
        },
      ),
    );
  }
}

/// Where the user is, whether an official warning covers them, and the weather.
class _TopCard extends ConsumerWidget {
  const _TopCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final where = ref.watch(locationProvider), here = ref.watch(alertsHereProvider);
    final snapshot = ref.watch(alertsProvider).value, weather = ref.watch(weatherProvider).value;
    final (status, tone) = where.point == null
        ? where.problem == LocationProblem.rough
              ? (tr('Location not clear. Tap to set it'), Tone.amber)
              : (tr('Set your location'), Tone.blue)
        : where.old && where.time != null
        ? (tr('You were here {0}. Tap to update', [agoText(where.time!)]), Tone.amber)
        : here.isNotEmpty
        ? (here.length == 1 ? tr('1 warning here') : tr('{0} warnings here', [here.length]), here.first.level.tone)
        : snapshot?.checked == null
        ? (tr('Warnings not checked yet'), Tone.slate)
        : snapshot!.failed && DateTime.now().difference(snapshot.checked!).inHours >= 1
        ? (tr('Warnings last checked {0}', [agoText(snapshot.checked!)]), Tone.amber)
        : (tr('No warnings here'), Tone.green);
    return Column(
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => showLocationSheet(context),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
                      child: Row(
                        children: [
                          where.searching
                              ? const SizedBox.square(
                                  dimension: 42,
                                  child: Padding(
                                    padding: EdgeInsets.all(10),
                                    child: CircularProgressIndicator(strokeWidth: 2.6),
                                  ),
                                )
                              : IconTile(
                                  where.chosen ? Icons.location_city_rounded : Icons.location_on_rounded,
                                  size: 42,
                                ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  where.district != null
                                      ? tr(where.district!)
                                      : (where.point == null ? 'SafeEvac' : tr('Your location')),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleLarge,
                                ),
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(color: tone.strong(context), shape: BoxShape.circle),
                                    ),
                                    Expanded(
                                      child: Text(
                                        status,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.text.bodyMedium?.copyWith(
                                          color: tone.strong(context),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (weather != null)
                  InkWell(
                    onTap: () => ref.read(tabProvider.notifier).open(AppTab.alerts),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Semantics(
                        label: '${weather.temperature.round()} degrees, ${sky(weather.code).$2}',
                        excludeSemantics: true,
                        child: Row(
                          children: [
                            Icon(sky(weather.code).$1, color: skyColour(weather.code), size: 26),
                            const SizedBox(width: 6),
                            Text('${weather.temperature.round()}°', style: context.text.titleLarge),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (here.firstOrNull case final alert?) ...[const SizedBox(height: 8), _WarningStrip(alert)],
      ],
    );
  }
}

class _WarningStrip extends StatelessWidget {
  const _WarningStrip(this.alert);
  final Alert alert;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: ListRow(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      leading: IconTile(alert.hazard?.icon ?? Icons.warning_rounded, solid: alert.level.solid, size: 42),
      title: alert.type,
      detail: '${tr(alert.level.label)} · ${tr('until {0}', [alertTime(alert.ends)])}',
      maxLines: 1,
      trailing: const Chevron(),
      onTap: () => push<void>(context, AlertScreen(alert)),
    ),
  );
}
