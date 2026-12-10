import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/background_check.dart';
import 'package:disaster_evacuation_app/features/family/check_in.dart';
import 'package:disaster_evacuation_app/features/guides/guides_data.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/home/home_sheet.dart';
import 'package:disaster_evacuation_app/features/location/fix_location.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/me/medical_id.dart';
import 'package:disaster_evacuation_app/features/me/readiness.dart';
import 'package:disaster_evacuation_app/features/me/saved_places.dart';
import 'package:disaster_evacuation_app/features/practice/practice.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider), ready = ref.watch(readinessProvider);
    final change = ref.read(settingsProvider.notifier).change;
    final steps = [
      (ready.location, 'Turn on location', () => fixLocation(context, ref)),
      (ready.family, 'Add a family contact', () => addContact(context, ref)),
      (ready.notify, 'Turn on warning notifications', () => _setNotify(context, ref, on: true)),
      (ready.medical, 'Fill in your medical ID', () => push<void>(context, const MedicalForm())),
      (ready.places, 'Save your home', () => addSavedPlace(context, ref)),
      (ready.bag, 'Pack an emergency bag', () => push<void>(context, const KitScreen())),
    ];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.name.isEmpty ? tr('Me') : s.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.displaySmall,
                ),
              ),
              Initials(s.name, size: 50),
            ],
          ),
          const SizedBox(height: 18),
          const MedicalCard(),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    ReadyRing(ready, size: 64),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(ready.done == ready.total ? "You're ready" : 'Get ready'),
                            style: context.text.titleLarge,
                          ),
                          Text(
                            tr(
                              ready.done == ready.total
                                  ? 'Practise the way to safety once a year.'
                                  : 'A few minutes now can save your family later.',
                            ),
                            style: context.text.bodyMedium?.copyWith(color: context.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final (done, title, onTap) in steps)
                  InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          Icon(
                            done ? Icons.check_circle_rounded : Icons.circle_outlined,
                            color: done ? Solid.safe : context.muted,
                            size: 24,
                            semanticLabel: tr(done ? 'Done' : 'Not done'),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              tr(title),
                              style: context.text.bodyLarge?.copyWith(color: done ? context.muted : null),
                            ),
                          ),
                          if (!done) const Chevron(),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SectionTitle('Family', action: 'Add', onAction: () => addContact(context, ref)),
          RowGroup(
            children: [
              for (final (i, c) in s.contacts.indexed)
                ListRow(
                  leading: Initials(c.name),
                  title: c.name,
                  detail: c.phone,
                  onTap: () => call(context, c.phone),
                  trailing: IconButton(
                    tooltip: tr('Remove {0}', [c.name]),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => change((s) => s.copyWith(contacts: [...s.contacts]..removeAt(i))),
                  ),
                ),
              ListRow(
                leading: const IconTile(Icons.how_to_reg_rounded, tone: Tone.green),
                title: "Tell family you're safe",
                detail: 'By text message or WhatsApp, with your location',
                trailing: const Chevron(),
                onTap: () => showCheckIn(context),
              ),
            ],
          ),
          SectionTitle('My places', action: 'Add', onAction: () => addSavedPlace(context, ref)),
          if (s.saved.isEmpty)
            RowGroup(
              children: [
                ListRow(
                  leading: const IconTile(Icons.add_location_alt_rounded, tone: Tone.slate),
                  title: 'Add home, work or school',
                  detail: 'See official warnings there and get directions fast',
                  trailing: const Chevron(),
                  onTap: () => addSavedPlace(context, ref),
                ),
              ],
            )
          else
            RowGroup(children: [for (final p in s.saved) SavedPlaceRow(p)]),
          const SectionTitle('Practise'),
          RowGroup(
            children: [
              ListRow(
                leading: const IconTile(Icons.sports_score_rounded, tone: Tone.amber),
                title: 'Practice drill',
                detail: 'Pretend there is a disaster and follow the way to safety. Nothing is sent to anyone.',
                maxLines: 3,
                trailing: const Chevron(),
                onTap: () => _startDrill(context, ref),
              ),
              ListRow(
                leading: const IconTile(Icons.backpack_rounded, tone: Tone.green),
                title: 'Emergency bag',
                detail: tr('{0} of {1} things packed', [s.packed.length, kitItems.length]),
                trailing: const Chevron(),
                onTap: () => push<void>(context, const KitScreen()),
              ),
            ],
          ),
          const SectionTitle('Settings'),
          RowGroup(
            children: [
              SwitchRow(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                icon: Icons.notifications_rounded,
                title: 'Warning notifications',
                detail: 'Can arrive late or not at all. They do not replace official alerts.',
                on: s.notify,
                onChanged: (on) => _setNotify(context, ref, on: on),
              ),
              SwitchRow(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                icon: Icons.volume_up_rounded,
                title: 'Spoken directions',
                on: s.voice,
                onChanged: (on) => change((s) => s.copyWith(voice: on)),
              ),
              ListRow(
                leading: const IconTile(Icons.translate_rounded, tone: Tone.slate, size: 44),
                title: 'Language',
                detail: s.language.label,
                trailing: const Chevron(),
                onTap: () => _pickLanguage(context),
              ),
              ListRow(
                leading: const IconTile(Icons.info_outline_rounded, tone: Tone.slate, size: 44),
                title: 'Sources and limits',
                detail: 'Where the information comes from',
                trailing: const Chevron(),
                onTap: () => push<void>(context, const SourcesScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Future<void> _setNotify(BuildContext context, WidgetRef ref, {required bool on}) async {
    final allowed = await setBackgroundChecks(on: on);
    ref.read(settingsProvider.notifier).change((s) => s.copyWith(notify: on && allowed));
    if (on && !allowed && context.mounted) snack(context, 'Allow notifications for SafeEvac in phone settings first.');
  }

  static Future<void> _startDrill(BuildContext context, WidgetRef ref) async {
    final here = ref.read(locationProvider).point;
    if (here == null) return snack(context, 'Set your location first.');
    final hazard = await showSheet<Hazard>(
      context,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Practise for what?'), style: context.text.headlineSmall),
            const SizedBox(height: 10),
            for (final h in Hazard.values)
              if (h != Hazard.medical)
                ListRow(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  leading: IconTile(h.icon, tone: h.tone),
                  title: h.label,
                  onTap: () => Navigator.pop(context, h),
                ),
          ],
        ),
      ),
    );
    if (hazard == null || !context.mounted) return;
    ref.read(practiceProvider.notifier).start(here, hazard);
    showSafePlaces(context, ref, hazard);
  }
}

Future<void> _pickLanguage(BuildContext context) => showSheet<void>(
  context,
  Consumer(
    builder: (context, ref, _) {
      final current = ref.watch(settingsProvider.select((s) => s.language));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('Language'), style: context.text.headlineSmall),
          const SizedBox(height: 10),
          for (final l in Language.values)
            ListRow(
              padding: const EdgeInsets.symmetric(vertical: 12),
              title: l.label,
              detail: l == Language.tamil ? 'Main screens. Guides and long texts are in English.' : null,
              trailing: l == current ? Icon(Icons.check_rounded, color: context.colours.brand) : null,
              onTap: () {
                Navigator.pop(context);
                ref.read(settingsProvider.notifier).change((s) => s.copyWith(language: l));
              },
            ),
        ],
      );
    },
  ),
);

class KitScreen extends ConsumerWidget {
  const KitScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packed = ref.watch(settingsProvider.select((s) => s.packed));
    return Scaffold(
      appBar: AppBar(title: Text(tr('Emergency bag'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: packed.length / kitItems.length,
              minHeight: 10,
              color: Solid.safe,
              backgroundColor: context.colours.line,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${tr('{0} of {1} things packed', [packed.length, kitItems.length])}. '
            '${tr('Keep it near the door, and check food, water and medicines every 6 months.')}',
            style: context.text.bodyMedium?.copyWith(color: context.muted),
          ),
          const SizedBox(height: 16),
          RowGroup(
            children: [
              for (final item in kitItems)
                CheckboxListTile(
                  title: Text(item, style: context.text.bodyLarge),
                  value: packed.contains(item),
                  activeColor: Solid.safe,
                  checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  onChanged: (on) => ref
                      .read(settingsProvider.notifier)
                      .change((s) => s.copyWith(packed: {...s.packed.where((p) => p != item), if (on!) item})),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Sources and limits'))),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        for (final (icon, title, text) in const [
          (
            Icons.campaign_rounded,
            'Official warnings',
            'SACHET, run by the National Disaster Management Authority. Needs internet. SafeEvac is not a government app.',
          ),
          (
            Icons.map_rounded,
            'Maps, roads and places',
            '© OpenStreetMap contributors, under the Open Database Licence. Map design data by Protomaps. '
                'Saved on 9 December 2026, so new roads may be missing.',
          ),
          (
            Icons.terrain_rounded,
            'Ground height',
            'Terrain Tiles on AWS. Good to within several metres, so treat it as a rough guide in flat places.',
          ),
          (
            Icons.cloud_rounded,
            'Weather, air and sea',
            'Open-Meteo.com, under CC BY 4.0. Your position is rounded to about 1 km before it is sent. The risk '
                'levels are an estimate by SafeEvac, not an official warning.',
          ),
          (Icons.radar_rounded, 'Rain radar', 'RainViewer.com. Switched off until you turn it on.'),
          (Icons.vibration_rounded, 'Earthquakes', 'US Geological Survey.'),
          (
            Icons.help_outline_rounded,
            'What SafeEvac cannot know',
            'Whether a building is open, full or damaged, how deep water is, or whether a road was cut off today. '
                'Use your eyes and follow officials.',
          ),
          (
            Icons.lock_rounded,
            'Your privacy',
            'There is no account and no SafeEvac server. Contacts, your medical ID, saved places and marked dangers '
                'stay on this phone.',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconTile(icon, tone: Tone.slate, size: 42),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr(title), style: context.text.titleMedium),
                        const SizedBox(height: 2),
                        Text(tr(text), style: context.text.bodyMedium?.copyWith(color: context.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
