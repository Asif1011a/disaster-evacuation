import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/guides/guides_data.dart';
import 'package:disaster_evacuation_app/features/home/home_sheet.dart';
import 'package:disaster_evacuation_app/features/journey/journey.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class GuidesScreen extends StatefulWidget {
  const GuidesScreen({super.key});

  @override
  State<GuidesScreen> createState() => _GuidesScreenState();
}

class _GuidesScreenState extends State<GuidesScreen> {
  var _search = '';

  @override
  Widget build(BuildContext context) {
    final groups = [
      for (final (title, guides) in const [('First aid', firstAidGuides), ('Disasters', disasterGuides)])
        (
          title,
          [
            for (final g in guides)
              if (g.matches(_search)) g,
          ],
        ),
    ];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(tr('Learn'), style: context.text.displaySmall),
          const SizedBox(height: 4),
          Text(
            tr('Saved on this phone. Works with no internet.'),
            style: context.text.bodyMedium?.copyWith(color: context.muted),
          ),
          const SizedBox(height: 16),
          TextField(
            decoration: InputDecoration(
              hintText: tr('Search, such as "snake" or "burn"'),
              prefixIcon: const Icon(Icons.search_rounded),
              fillColor: context.colours.surface,
            ),
            onChanged: (text) => setState(() => _search = text.trim()),
          ),
          if (groups.every((g) => g.$2.isEmpty))
            const Padding(
              padding: EdgeInsets.only(top: 20),
              child: Notice(
                icon: Icons.search_off_rounded,
                text: 'No guide matches. Try one simple word, or call 112.',
              ),
            ),
          for (final (title, guides) in groups)
            if (guides.isNotEmpty) ...[
              SectionTitle(title),
              TileGrid(wideFirst: true, children: [for (final (i, g) in guides.indexed) _GuideTile(g, lead: i == 0)]),
            ],
          const SectionTitle('Emergency numbers'),
          RowGroup(
            children: [
              for (final (number, label, icon, tone) in helplines)
                ListRow(
                  leading: IconTile(icon, tone: tone),
                  title: number,
                  detail: label,
                  trailing: const IconTile(Icons.call_rounded, solid: Solid.safe, size: 42),
                  onTap: () => call(context, number),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GuideTile extends StatelessWidget {
  const _GuideTile(this.guide, {required this.lead});
  final Guide guide;

  /// The first one in a list is drawn across the screen in full colour.
  final bool lead;

  @override
  Widget build(BuildContext context) {
    final tone = guide.hazard?.tone ?? Tone.rose;
    final icon = Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: lead ? Colors.white.withValues(alpha: 0.18) : tone.soft(context),
        shape: BoxShape.circle,
      ),
      child: Icon(guide.icon, color: lead ? Colors.white : tone.strong(context), size: 27),
    );
    void open() => push<void>(context, GuideScreen(guide));
    if (lead) {
      return HeroCard(
        colour: guide.hazard == null ? const Color(0xFFC42B4B) : null,
        onTap: open,
        child: Row(
          children: [
            icon,
            const SizedBox(width: 14),
            Expanded(
              child: Text(tr(guide.title), style: context.text.titleLarge?.copyWith(color: Colors.white, fontSize: 20)),
            ),
            const Icon(Icons.arrow_forward_rounded),
          ],
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: open,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            icon,
            const SizedBox(height: 12),
            Text(tr(guide.title), style: context.text.titleMedium),
          ],
        ),
      ),
    );
  }
}

class GuideScreen extends ConsumerStatefulWidget {
  const GuideScreen(this.guide, {super.key});
  final Guide guide;

  @override
  ConsumerState<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends ConsumerState<GuideScreen> {
  late final _voice = ref.read(voiceProvider);
  var _reading = false;

  @override
  void dispose() {
    if (_reading) _voice.stop();
    super.dispose();
  }

  void _read() {
    setState(() => _reading = !_reading);
    _reading
        ? _voice.say([for (final (h, s) in widget.guide.sections) '$h. ${s.join(' ')}'].join(' '), english: true)
        : _voice.stop();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.guide;
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            onPressed: _read,
            icon: Icon(_reading ? Icons.stop_rounded : Icons.volume_up_rounded),
            label: Text(tr(_reading ? 'Stop' : 'Read aloud')),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: context.colours.surface,
          border: Border(top: BorderSide(color: context.colours.line)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Solid.sos),
                    onPressed: () => call(context, g.call),
                    icon: const Icon(Icons.call_rounded),
                    label: Text(tr('Call {0}', [g.call])),
                  ),
                ),
                if (g.hazard case final hazard?) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => showSafePlaces(context, ref, hazard),
                      child: Text(tr('Safe places')),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          IconTile(g.icon, tone: g.hazard?.tone ?? Tone.rose, size: 68),
          const SizedBox(height: 16),
          Text(tr(g.title), style: context.text.displaySmall),
          for (final (heading, steps) in g.sections) ...[
            SectionTitle(heading),
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                children: [
                  for (final (i, step) in steps.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Mark(number: heading.startsWith('Do not') ? null : i + 1),
                          const SizedBox(width: 14),
                          Expanded(child: Text(step, style: context.text.bodyLarge)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Based on: ${g.source}. This is not a replacement for training or a doctor.',
            style: context.text.bodySmall?.copyWith(color: context.muted),
          ),
        ],
      ),
    );
  }
}

/// A step number, or a cross for things not to do.
class _Mark extends StatelessWidget {
  const _Mark({required this.number});
  final int? number;

  @override
  Widget build(BuildContext context) {
    final tone = number == null ? Tone.red : Tone.blue;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone.soft(context), shape: BoxShape.circle),
      child: number == null
          ? Icon(Icons.close_rounded, size: 18, color: tone.strong(context))
          : Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: tone.strong(context)),
            ),
    );
  }
}
