import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A card to show a doctor or rescuer: blood group, allergies and who to call.
class MedicalCard extends ConsumerWidget {
  const MedicalCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider), filled = s.medical.isNotEmpty;
    const white = Colors.white;
    return AppCard(
      colour: const Color(0xFFC42B4B),
      padding: const EdgeInsets.all(18),
      onTap: () => push<void>(context, filled ? const MedicalScreen() : const MedicalForm()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.medical_information_rounded, color: white, size: 24),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('Medical ID'), style: context.text.titleMedium?.copyWith(color: white))),
              const Icon(Icons.chevron_right_rounded, color: white),
            ],
          ),
          const SizedBox(height: 16),
          if (!filled)
            Text(
              tr('Add your blood group, allergies and medicines, so a rescuer can help you faster.'),
              style: context.text.bodyMedium?.copyWith(color: white),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.name.isEmpty ? tr('Your name') : s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.headlineSmall?.copyWith(color: white),
                      ),
                      Text(
                        s.medical[MedicalField.allergies] == null
                            ? tr('No allergies entered')
                            : '${tr('Allergies')}: ${s.medical[MedicalField.allergies]}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodyMedium?.copyWith(color: white),
                      ),
                    ],
                  ),
                ),
                if (s.medical[MedicalField.blood] case final blood?) ...[
                  const SizedBox(width: 12),
                  Text(blood, style: context.text.displaySmall?.copyWith(color: white)),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

/// The medical ID in large letters, to hold up to someone.
class MedicalScreen extends ConsumerWidget {
  const MedicalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Medical ID')),
        actions: [
          TextButton(onPressed: () => push<void>(context, const MedicalForm()), child: Text(tr('Edit'))),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (s.name.isNotEmpty) ...[
            Text(s.name, style: context.text.displaySmall),
            const SizedBox(height: 16),
          ],
          RowGroup(
            children: [
              for (final f in MedicalField.values)
                if (s.medical[f] case final value?)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconTile(f.icon, tone: Tone.red),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr(f.label), style: context.text.bodyMedium?.copyWith(color: context.muted)),
                              Text(value, style: context.text.headlineSmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
          if (s.contacts.isNotEmpty) ...[
            const SectionTitle('Emergency contacts'),
            RowGroup(
              children: [
                for (final c in s.contacts)
                  ListRow(
                    title: c.name,
                    detail: c.phone,
                    trailing: const IconTile(Icons.call_rounded, solid: Solid.safe, size: 44),
                    onTap: () => call(context, c.phone),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Text(
            tr('Entered by the owner of this phone. It is kept only on this phone.'),
            style: context.text.bodySmall?.copyWith(color: context.muted),
          ),
        ],
      ),
    );
  }
}

class MedicalForm extends ConsumerStatefulWidget {
  const MedicalForm({super.key});

  @override
  ConsumerState<MedicalForm> createState() => _MedicalFormState();
}

class _MedicalFormState extends ConsumerState<MedicalForm> {
  static const _groups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  late final _settings = ref.read(settingsProvider);
  late final _name = TextEditingController(text: _settings.name);
  late final _fields = {
    for (final f in MedicalField.values)
      if (f != MedicalField.blood) f: TextEditingController(text: _settings.medical[f]),
  };
  late String? _blood = _settings.medical[MedicalField.blood];

  @override
  void dispose() {
    _name.dispose();
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            name: _name.text.trim(),
            medical: {
              MedicalField.blood: ?_blood,
              for (final MapEntry(:key, :value) in _fields.entries)
                if (value.text.trim().isNotEmpty) key: value.text.trim(),
            },
          ),
        );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(tr(text), style: context.text.titleMedium),
    );
    return Scaffold(
      appBar: AppBar(title: Text(tr('Medical ID'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: _save, child: Text(tr('Save'))),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          label('Your name'),
          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: _box(context, '')),
          label('Blood group'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in _groups)
                ChoicePill(
                  label: g,
                  floating: true,
                  selected: g == _blood,
                  onTap: () => setState(() => _blood = g == _blood ? null : g),
                ),
            ],
          ),
          for (final MapEntry(key: f, value: field) in _fields.entries) ...[
            label(f.label),
            TextField(
              controller: field,
              keyboardType: f == MedicalField.age ? TextInputType.number : TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: f == MedicalField.age ? 1 : 3,
              decoration: _box(context, f.example),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _box(BuildContext context, String hint) =>
      InputDecoration(hintText: hint.isEmpty ? null : hint, fillColor: context.colours.surface);
}
