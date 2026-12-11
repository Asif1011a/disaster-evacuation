import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/map/map_icons.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Travel time, the fact people look for first.
class TravelTime extends StatelessWidget {
  const TravelTime(this.option, {super.key, this.colour});
  final Option option;
  final Color? colour;

  @override
  Widget build(BuildContext context) => Text(
    '${option.byRoad ? '' : '~'}${durationText(option.seconds)}',
    style: context.text.titleLarge?.copyWith(color: colour),
  );
}

Future<void> showPlace(BuildContext context, Place place, {Hazard? hazard}) =>
    showSheet<void>(context, _PlaceDetails(place, hazard));

class _PlaceDetails extends ConsumerWidget {
  const _PlaceDetails(this.place, this.hazard);
  final Place place;
  final Hazard? hazard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(placeReportsProvider)[place.id];
    final here = ref.watch(locationProvider.select((l) => l.point));
    final number = place.phone.isNotEmpty
        ? place.phone
        : switch (place.kind) {
            PlaceKind.hospital => '108',
            PlaceKind.police => '112',
            PlaceKind.fire => '101',
            _ => '1077',
          };
    void go(TravelMode mode) => startJourney(context, ref, place, hazard: hazard, mode: mode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(place.kind.icon, solid: place.kind.solid, size: 54),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(place.title, style: context.text.headlineSmall),
                  if (place.tamilName.isNotEmpty && place.tamilName != place.name)
                    Text(place.tamilName, style: context.text.bodyLarge),
                  Text(
                    [
                      tr(place.kind.label),
                      place.district,
                      if (here != null) tr('{0} in a straight line', [distanceText(here.distanceTo(place.point))]),
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: context.text.bodyMedium?.copyWith(color: context.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => go(TravelMode.walk),
                icon: const Icon(Icons.directions_walk_rounded),
                label: Text(tr('Walk')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => go(TravelMode.drive),
                icon: const Icon(Icons.directions_car_rounded),
                label: Text(tr('Drive')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => call(context, number),
          icon: const Icon(Icons.call_rounded, size: 20),
          label: Text(tr(number == '1077' ? 'Ask 1077 if it is open' : 'Call {0}', [number])),
        ),
        const SizedBox(height: 20),
        _Fact(Icons.info_outline_rounded, tr(place.trust)),
        if (place.seaKm < 900)
          _Fact(
            Icons.terrain_rounded,
            tr('Ground about {0} m above the sea', [place.height]) +
                (place.seaKm < 100
                    ? ', ${tr('{0} km from the coast', [place.seaKm < 1 ? '<1' : place.seaKm.round()])}'
                    : ''),
          ),
        const SizedBox(height: 8),
        Text(
          report == null
              ? tr('Have you been there? Mark it on this phone.')
              : tr('You marked this {0}', [agoText(report.time)]),
          style: context.text.bodyMedium?.copyWith(color: context.muted),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, icon, open) in const [
              ('Open', Icons.check_rounded, true),
              ('Closed or unsafe', Icons.block_rounded, false),
            ])
              ChoicePill(
                label: label,
                icon: icon,
                selected: report?.open == open,
                onTap: () =>
                    ref.read(placeReportsProvider.notifier).set(place, open: report?.open == open ? null : open),
              ),
          ],
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 21, color: context.muted),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: context.text.bodyMedium)),
      ],
    ),
  );
}
