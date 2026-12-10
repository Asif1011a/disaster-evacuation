import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/weather/weather_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the map marks. One group at a time keeps it readable.
enum MapFilter {
  shelter('Shelters', Icons.night_shelter_rounded, [
    PlaceKind.shelter,
    PlaceKind.school,
    PlaceKind.college,
    PlaceKind.hall,
  ]),
  hospital('Hospitals', Icons.local_hospital_rounded, [PlaceKind.hospital]),
  rescue('Police and fire', Icons.local_police_rounded, [PlaceKind.police, PlaceKind.fire]),
  open('Open ground', Icons.park_rounded, [PlaceKind.open]);

  const MapFilter(this.label, this.icon, this.kinds);
  final String label;
  final IconData icon;
  final List<PlaceKind> kinds;
}

typedef MapLayers = ({MapFilter filter, bool radar});

final mapLayersProvider = NotifierProvider<MapLayersNotifier, MapLayers>(MapLayersNotifier.new);

class MapLayersNotifier extends Notifier<MapLayers> {
  @override
  MapLayers build() => (filter: MapFilter.shelter, radar: false);
  void choose(MapFilter filter) => state = (filter: filter, radar: state.radar);
  void radar({required bool on}) => state = (filter: state.filter, radar: on);
}

final shownPlacesProvider = Provider<List<Place>>((ref) {
  final kinds = ref.watch(mapLayersProvider.select((l) => l.filter)).kinds;
  return [
    for (final p in ref.watch(placesProvider).value?.places ?? const <Place>[])
      if (kinds.contains(p.kind)) p,
  ];
});

/// The address of the newest radar picture, while radar is switched on.
final radarProvider = FutureProvider<String?>(
  (ref) async => ref.watch(mapLayersProvider.select((l) => l.radar)) ? latestRadar() : null,
);

Future<void> showLayers(BuildContext context) => showSheet<void>(
  context,
  Consumer(
    builder: (context, ref, _) {
      final layers = ref.watch(mapLayersProvider), notifier = ref.read(mapLayersProvider.notifier);
      final radar = ref.watch(radarProvider);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('Show on the map'), style: context.text.headlineSmall),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final f in MapFilter.values)
                Expanded(
                  child: QuickAction(
                    icon: f.icon,
                    label: f.label,
                    tone: f == layers.filter ? Tone.blue : Tone.slate,
                    ring: f == layers.filter,
                    onTap: () => notifier.choose(f),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(),
          SwitchRow(
            icon: Icons.radar_rounded,
            title: 'Rain radar',
            detail: !layers.radar
                ? 'Where it is raining now. Needs internet.'
                : radar.isLoading
                ? 'Loading'
                : radar.value == null
                ? 'Not available now. Check your internet.'
                : 'Live from RainViewer. Zoom out to see more.',
            on: layers.radar,
            onChanged: (on) => notifier.radar(on: on),
          ),
        ],
      );
    },
  ),
);
