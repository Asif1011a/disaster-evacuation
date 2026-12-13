import 'package:disaster_evacuation_app/app/logo.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/home/district_picker.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown once: what the app does, what it cannot do, and where the user is.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final where = ref.watch(locationProvider), language = ref.watch(settingsProvider.select((s) => s.language));
    final change = ref.read(settingsProvider.notifier).change;
    void done() => change((s) => s.copyWith(welcomed: true));
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: SegmentedButton<Language>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: [for (final l in Language.values) ButtonSegment(value: l, label: Text(l.label))],
                  selected: {language},
                  onSelectionChanged: (s) => change((old) => old.copyWith(language: s.first)),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    const SizedBox(height: 28),
                    const Align(alignment: Alignment.centerLeft, child: Logo(size: 84)),
                    const SizedBox(height: 24),
                    Text('SafeEvac', style: context.text.displaySmall?.copyWith(fontSize: 40)),
                    const SizedBox(height: 6),
                    Text(
                      tr('Find your way to safety in Tamil Nadu, even with no internet.'),
                      style: context.text.titleMedium?.copyWith(
                        color: context.muted,
                        fontWeight: FontWeight.w400,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 34),
                    for (final (icon, tone, title, text) in const [
                      (
                        Icons.alt_route_rounded,
                        Tone.blue,
                        'Routes that avoid danger',
                        'Walking and driving directions saved on this phone',
                      ),
                      (
                        Icons.campaign_rounded,
                        Tone.amber,
                        'Official warnings',
                        'From the government, for your exact area',
                      ),
                      (Icons.sos_rounded, Tone.red, 'SOS without a network', 'Reaches nearby phones over Bluetooth'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: ListRow(
                          padding: EdgeInsets.zero,
                          leading: IconTile(icon, tone: tone, size: 52),
                          title: title,
                          detail: text,
                        ),
                      ),
                  ],
                ),
              ),
              if (where.problem case final problem?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${tr(problem.text)}. ${tr('You can choose your district instead.')}',
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium?.copyWith(color: Tone.red.strong(context)),
                  ),
                ),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
                onPressed: where.searching
                    ? null
                    : () async {
                        await ref.read(locationProvider.notifier).locate(ask: true);
                        if (ref.read(locationProvider).point != null) done();
                      },
                icon: const Icon(Icons.my_location_rounded),
                label: Text(tr(where.searching ? 'Finding you' : 'Use my location')),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () async {
                  if (await pickDistrict(context)) done();
                },
                child: Text(tr('Choose my district instead')),
              ),
              Text(
                tr('SafeEvac does not replace official warnings. Follow the police, district officials and 112.'),
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(color: context.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
