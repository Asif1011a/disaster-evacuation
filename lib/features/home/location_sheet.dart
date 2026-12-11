import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/home/district_picker.dart';
import 'package:disaster_evacuation_app/features/location/fix_location.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// How the app knows where the user is, and how to change it.
Future<void> showLocationSheet(BuildContext context) => showSheet<void>(
  context,
  Consumer(
    builder: (context, ref, _) {
      final where = ref.watch(locationProvider);
      final detail = where.point == null
          ? where.problem?.text ?? 'Needed for warnings and directions'
          : where.chosen
          ? 'You chose this district. Directions need your exact location.'
          : '${tr('Correct to about {0}', [distanceText(where.accuracy)])}'
                '${where.time == null ? '' : ', ${agoText(where.time!)}'}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(where.district ?? 'Your location'), style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text(tr(detail), style: context.text.bodyMedium?.copyWith(color: context.muted)),
          if (!where.searching && !where.chosen) ...[
            const SizedBox(height: 10),
            Text(
              tr(
                where.problem == LocationProblem.rough
                    ? 'Go outside or near a window, and allow "Precise" location for SafeEvac. Then try again.'
                    : 'Is this the wrong place? Go outside or near a window and try again. Walls can block GPS.',
              ),
              style: context.text.bodyMedium,
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: where.searching
                ? null
                : () async {
                    await fixLocation(context, ref);
                    if (context.mounted && ref.read(locationProvider).live) Navigator.pop(context);
                  },
            icon: const Icon(Icons.my_location_rounded),
            label: Text(tr(where.searching ? 'Finding you' : 'Use my location')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              if (await pickDistrict(context) && context.mounted) Navigator.pop(context);
            },
            icon: const Icon(Icons.location_city_rounded),
            label: Text(tr('Choose my district instead')),
          ),
        ],
      );
    },
  ),
);
