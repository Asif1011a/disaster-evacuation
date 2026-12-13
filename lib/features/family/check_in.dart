import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:disaster_evacuation_app/features/sos/sos_message.dart';
import 'package:disaster_evacuation_app/features/sos/sos_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Tells the family you are safe, or asks if they are. The user always presses send themselves.
Future<void> showCheckIn(BuildContext context) => showSheet<void>(
  context,
  Consumer(
    builder: (context, ref, _) {
      final settings = ref.watch(settingsProvider), where = ref.watch(locationProvider);
      final safe = helpText(settings.name, SosNeed.safe, where);
      final asking = tr('Are you safe? Please reply and send me your location.');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr("Tell family you're safe"), style: context.text.headlineSmall),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Tone.green.soft(context), borderRadius: BorderRadius.circular(18)),
            child: Text(safe, style: context.text.bodyMedium),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => sendText(context, settings.phones, safe),
                  icon: const Icon(Icons.sms_rounded),
                  label: Text(tr('Text message')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Solid.safe),
                  onPressed: () => sendWhatsApp(context, safe),
                  icon: const Icon(Icons.chat_rounded),
                  label: const Text('WhatsApp'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr('A text message can get through when the internet is down. You press send.'),
            style: context.text.bodySmall?.copyWith(color: context.muted),
          ),
          SectionTitle('Family', action: 'Add', onAction: () => addContact(context, ref)),
          if (settings.contacts.isEmpty)
            Text(
              tr('Add the people you want to reach in an emergency.'),
              style: context.text.bodyMedium?.copyWith(color: context.muted),
            )
          else
            for (final c in settings.contacts)
              ListRow(
                padding: const EdgeInsets.symmetric(vertical: 8),
                leading: Initials(c.name),
                title: c.name,
                detail: c.phone,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: tr('Ask if they are safe'),
                      onPressed: () => sendText(context, [c.phone], asking),
                      icon: Icon(Icons.contact_support_rounded, color: Tone.blue.strong(context)),
                    ),
                    IconButton(
                      tooltip: tr('Call {0}', [c.name]),
                      onPressed: () => call(context, c.phone),
                      icon: Icon(Icons.call_rounded, color: Tone.green.strong(context)),
                    ),
                  ],
                ),
              ),
        ],
      );
    },
  ),
);

/// Someone's first letters in a circle.
class Initials extends StatelessWidget {
  const Initials(this.name, {super.key, this.size = 46});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letters = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w.characters.first);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Tone.blue.soft(context), shape: BoxShape.circle),
      child: letters.isEmpty
          ? Icon(Icons.person_rounded, size: size * 0.5, color: Tone.blue.strong(context))
          : Text(
              letters.join().toUpperCase(),
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w600, color: Tone.blue.strong(context)),
            ),
    );
  }
}

Future<void> addContact(BuildContext context, WidgetRef ref) async {
  final contact = await showSheet<Contact>(context, const _ContactForm());
  if (contact == null) return;
  ref.read(settingsProvider.notifier).change((s) => s.copyWith(contacts: [...s.contacts, contact]));
}

class _ContactForm extends StatefulWidget {
  const _ContactForm();

  @override
  State<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<_ContactForm> {
  final _name = TextEditingController(), _phone = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final digits = _phone.text.replaceAll(RegExp('[^0-9+]'), '');
    if (_name.text.trim().isEmpty) return setState(() => _problem = 'Enter a name');
    if (digits.length < 10) return setState(() => _problem = 'Enter a phone number with 10 digits');
    Navigator.pop(context, Contact(_name.text.trim(), digits));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(tr('Add a family contact'), style: context.text.headlineSmall),
      const SizedBox(height: 16),
      TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(hintText: tr('Name'), prefixIcon: const Icon(Icons.person_rounded)),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(hintText: tr('Phone number'), prefixIcon: const Icon(Icons.call_rounded)),
      ),
      if (_problem case final problem?)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(tr(problem), style: context.text.bodyMedium?.copyWith(color: Tone.red.strong(context))),
        ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _save, child: Text(tr('Save contact'))),
    ],
  );
}
