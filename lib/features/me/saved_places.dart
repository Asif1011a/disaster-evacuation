import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_screen.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/map/safe_map.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One saved place, with the official warnings that cover it.
class SavedPlaceRow extends ConsumerWidget {
  const SavedPlaceRow(this.place, {super.key, this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10)});
  final SavedPlace place;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsAtProvider(place.point));
    final here = ref.watch(locationProvider.select((l) => l.point));
    final checked = ref.watch(alertsProvider).value?.checked != null;
    return ListRow(
      padding: padding,
      leading: IconTile(place.kind.icon, tone: alerts.firstOrNull?.level.tone ?? Tone.slate),
      title: place.name,
      detail: [
        alerts.isNotEmpty
            ? tr(alerts.first.type)
            : checked
            ? tr('No warnings')
            : tr('Warnings not checked yet'),
        if (here != null) tr('{0} away', [distanceText(here.distanceTo(place.point))]),
      ].join(' · '),
      trailing: const Chevron(),
      onTap: () => _open(context, ref),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) => showSheet<void>(
    context,
    Consumer(
      builder: (context, ref, _) {
        final alerts = ref.watch(alertsAtProvider(place.point));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconTile(place.kind.icon, size: 54),
                const SizedBox(width: 14),
                Expanded(child: Text(place.name, style: context.text.headlineSmall)),
              ],
            ),
            const SizedBox(height: 18),
            for (final a in alerts) Padding(padding: const EdgeInsets.only(bottom: 10), child: AlertCard(a)),
            FilledButton.icon(
              onPressed: () => startJourney(
                context,
                ref,
                Place(kind: PlaceKind.open, name: place.name, point: place.point, district: '', height: 0, seaKm: 999),
              ),
              icon: const Icon(Icons.navigation_rounded),
              label: Text(tr('Directions')),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                ref
                    .read(settingsProvider.notifier)
                    .change((s) => s.copyWith(saved: [...s.saved.where((p) => p.point != place.point)]));
                Navigator.pop(context);
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(tr('Remove this place')),
            ),
          ],
        );
      },
    ),
  );
}

void addSavedPlace(BuildContext context, WidgetRef ref) {
  final here = ref.read(locationProvider).point;
  if (here == null) return snack(context, 'Set your location first.');
  push<void>(context, _PickPlace(here));
}

class _PickPlace extends ConsumerStatefulWidget {
  const _PickPlace(this.start);
  final GeoPoint start;

  @override
  ConsumerState<_PickPlace> createState() => _PickPlaceState();
}

class _PickPlaceState extends ConsumerState<_PickPlace> {
  final _map = GlobalKey<SafeMapState>();
  final _name = TextEditingController();
  late var _kind = SavedKind.values.firstWhere(
    (k) => !ref.read(settingsProvider).saved.any((p) => p.kind == k),
    orElse: () => SavedKind.other,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Add a place'))),
    body: Column(
      children: [
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              SafeMap(key: _map, start: widget.start, zoom: 16),
              // The tip of the pin marks the spot.
              IgnorePointer(
                child: Transform.translate(
                  offset: const Offset(0, -26),
                  child: Stack(
                    alignment: const Alignment(0, -0.3),
                    children: [
                      // Fills the hole in the pin, so the map does not show through it.
                      const CircleAvatar(radius: 10, backgroundColor: Colors.white),
                      Icon(
                        Icons.location_on_rounded,
                        size: 60,
                        color: context.colours.brand,
                        shadows: const [Shadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 2))],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Material(
          color: context.colours.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('Move the map until the pin is on the place.'),
                    style: context.text.bodyMedium?.copyWith(color: context.muted),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final k in SavedKind.values)
                        ChoicePill(
                          label: k.label,
                          icon: k.icon,
                          selected: k == _kind,
                          onTap: () => setState(() => _kind = k),
                        ),
                    ],
                  ),
                  if (_kind == SavedKind.family || _kind == SavedKind.other) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(hintText: tr('Name, such as "Grandma"')),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () {
                      final typed = _name.text.trim();
                      final place = SavedPlace(
                        kind: _kind,
                        name: typed.isEmpty ? tr(_kind.label) : typed,
                        point: _map.currentState?.centre ?? widget.start,
                      );
                      ref.read(settingsProvider.notifier).change((s) => s.copyWith(saved: [...s.saved, place]));
                      Navigator.pop(context);
                    },
                    child: Text(tr('Save place')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
