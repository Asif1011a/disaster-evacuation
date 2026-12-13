import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/map/map_icons.dart';
import 'package:disaster_evacuation_app/features/map/map_layers.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The places that match every word, closest first. Works offline.
List<Place> searchPlaces(Iterable<Place> places, String text, {GeoPoint? here, MapFilter? filter, int limit = 40}) {
  final words = text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty && filter == null) return const [];
  final found = [
    for (final p in places)
      if (filter == null || filter.kinds.contains(p.kind))
        if ('${p.name} ${p.tamilName} ${p.kind.label} ${p.district}'.toLowerCase() case final name
            when words.every(name.contains))
          (here == null ? 0.0 : here.distanceTo(p.point), p),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, p) in found.take(limit)) p];
}

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  var _text = '';
  MapFilter? _filter;

  @override
  Widget build(BuildContext context) {
    final places = ref.watch(placesProvider).value?.places ?? const <Place>[];
    final here = ref.watch(locationProvider.select((l) => l.point));
    final found = searchPlaces(places, _text, here: here, filter: _filter);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Search places'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: tr('Hospital, school or police station'),
                prefixIcon: const Icon(Icons.search_rounded),
                fillColor: context.colours.surface,
              ),
              onChanged: (text) => setState(() => _text = text),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final f in MapFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoicePill(
                      label: f.label,
                      icon: f.icon,
                      floating: true,
                      selected: _filter == f,
                      onTap: () => setState(() => _filter = _filter == f ? null : f),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                if (found.isNotEmpty)
                  RowGroup(
                    children: [
                      for (final p in found)
                        ListRow(
                          leading: IconTile(p.kind.icon, tone: p.kind.tone),
                          title: p.title,
                          detail: '${tr(p.kind.label)} · ${p.district}',
                          trailing: here == null
                              ? const Chevron()
                              : Text(distanceText(here.distanceTo(p.point)), style: context.text.labelLarge),
                          onTap: () => showPlace(context, p),
                        ),
                    ],
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Column(
                      children: [
                        IconTile(_text.isEmpty ? Icons.travel_explore_rounded : Icons.search_off_rounded, size: 72, tone: Tone.slate),
                        const SizedBox(height: 18),
                        Text(
                          tr(_text.isEmpty ? 'Find help anywhere in Tamil Nadu' : 'Nothing found'),
                          style: context.text.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr(_text.isEmpty ? '11,672 places saved on this phone' : 'Try one simple word'),
                          style: context.text.bodyMedium?.copyWith(color: context.muted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
