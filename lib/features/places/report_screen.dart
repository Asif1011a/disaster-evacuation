import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/map/safe_map.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Danger types people can mark, with the size of area each one covers.
const _dangers = [
  ('Flooded road', Icons.water_rounded, Tone.blue, 60.0),
  ('Road blocked', Icons.remove_road_rounded, Tone.amber, 35.0),
  ('Fire', Icons.local_fire_department_rounded, Tone.orange, 150.0),
  ('Fallen wires', Icons.electric_bolt_rounded, Tone.amber, 40.0),
  ('Damaged building', Icons.domain_disabled_rounded, Tone.slate, 60.0),
  ('Other danger', Icons.warning_rounded, Tone.red, 80.0),
];

void openReport(BuildContext context, GeoPoint? at) {
  if (at == null) return snack(context, 'Set your location first.');
  push<void>(context, ReportScreen(at));
}

/// Marks a danger area: move the map under the pin, choose what it is, done.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen(this.start, {super.key});
  final GeoPoint start;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  final _map = GlobalKey<SafeMapState>();
  var _kind = 0;
  double _scale = 1;

  @override
  Widget build(BuildContext context) {
    final (label, icon, _, radius) = _dangers[_kind];
    return Scaffold(
      appBar: AppBar(title: Text(tr('Report a danger'))),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                SafeMap(key: _map, start: widget.start, zoom: 16.5),
                IgnorePointer(
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Solid.sos,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 10, offset: Offset(0, 3))],
                    ),
                    child: Icon(icon, color: Colors.white, size: 26),
                  ),
                ),
                Positioned(
                  top: 12,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(color: const Color(0xCC111827), borderRadius: BorderRadius.circular(20)),
                      child: Text(
                        tr('Move the map to place the marker'),
                        style: context.text.labelLarge?.copyWith(color: Colors.white, fontSize: 14),
                      ),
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
                    for (final row in const [0, 3])
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = row; i < row + 3; i++)
                            Expanded(
                              child: QuickAction(
                                icon: _dangers[i].$2,
                                label: _dangers[i].$1,
                                tone: _dangers[i].$3,
                                ring: i == _kind,
                                onTap: () => setState(() => _kind = i),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    SegmentedButton<double>(
                      showSelectedIcon: false,
                      segments: [
                        for (final (name, size) in const [('Small', 0.6), ('Medium', 1.0), ('Large', 3.0)])
                          ButtonSegment(value: size, label: Text(tr(name))),
                      ],
                      selected: {_scale},
                      onSelectionChanged: (s) => setState(() => _scale = s.first),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        markDanger(ref, _map.currentState?.centre ?? widget.start, radius * _scale, label);
                        Navigator.pop(context);
                        snack(context, 'Marked. Routes on this phone will go around it for 48 hours.');
                      },
                      child: Text(tr('Mark it')),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('Only this phone sees it. Call 112 as well if someone is in danger.'),
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall?.copyWith(color: context.muted),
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
}

/// What is known about a danger area on the map.
Future<void> showDanger(BuildContext context, String id) => showSheet<void>(
  context,
  Consumer(
    builder: (context, ref, _) {
      final spot = ref.watch(dangerProvider).where((d) => d.id == id).firstOrNull;
      if (spot == null) return const SizedBox.shrink();
      final mine = ref.watch(reportedDangerProvider).any((d) => d.id == id);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListRow(
            padding: EdgeInsets.zero,
            leading: const IconTile(Icons.warning_rounded, solid: Solid.sos, size: 54),
            title: spot.label,
            detail: '${agoText(spot.added)} · ${tr('about {0} across', [distanceText(spot.radius * 2)])}',
          ),
          const SizedBox(height: 14),
          Text(tr('Routes go around this area.'), style: context.text.bodyLarge),
          if (mine) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () {
                ref.read(reportedDangerProvider.notifier).remove(id);
                Navigator.pop(context);
              },
              icon: const Icon(Icons.check_rounded),
              label: Text(tr('It is clear now')),
            ),
          ],
        ],
      );
    },
  ),
);
