import 'dart:math';

import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// A white rounded card with a soft shadow.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.colour});

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? colour;

  @override
  Widget build(BuildContext context) {
    final c = context.colours, radius = BorderRadius.circular(20);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [if (colour == null) BoxShadow(color: c.shadow, blurRadius: 16, offset: const Offset(0, 3))],
      ),
      child: Material(
        color: colour ?? c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: colour == null && context.dark ? BorderSide(color: c.line) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// The navy card that gives the answer on a screen. Text on it is white.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.colour});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? colour;

  /// Supporting text on navy.
  static const quiet = Color(0xFFB4C2E0);

  @override
  Widget build(BuildContext context) => AppCard(
    colour: colour ?? context.colours.hero,
    padding: padding,
    onTap: onTap,
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Colors.white),
      child: IconTheme.merge(
        data: const IconThemeData(color: Colors.white),
        child: child,
      ),
    ),
  );
}

/// An icon on a softly tinted, rounded square.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.tone = Tone.blue, this.size = 46, this.solid});

  final IconData icon;
  final Tone tone;
  final double size;

  /// A full-strength background with a white icon.
  final Color? solid;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: solid ?? tone.soft(context), borderRadius: BorderRadius.circular(size * 0.32)),
    child: Icon(icon, color: solid == null ? tone.strong(context) : Colors.white, size: size * 0.52),
  );
}

/// A row with a tinted icon, a title and a detail. The building block of most lists.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    this.leading,
    required this.title,
    this.detail,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.maxLines = 2,
  });

  final Widget? leading, trailing;
  final String title;
  final String? detail;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final int maxLines;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: padding,
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(title), style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (detail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      tr(detail!),
                      maxLines: maxLines,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(color: context.muted),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    ),
  );
}

/// Tiles in two columns. The first can stretch across both, and so does a last one that would be left alone.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.wideFirst = false, this.gap = 10});
  final List<Widget> children;
  final bool wideFirst;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final alone = (children.length - (wideFirst ? 1 : 0)).isOdd;
    return LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (i, child) in children.indexed)
            SizedBox(
              width: (wideFirst && i == 0) || (alone && i == children.length - 1)
                  ? box.maxWidth
                  : (box.maxWidth - gap) / 2,
              child: child,
            ),
        ],
      ),
    );
  }
}

/// Several rows in one card.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

class Chevron extends StatelessWidget {
  const Chevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(Icons.chevron_right_rounded, color: context.muted);
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction, this.top = 26});

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: action == null ? 12 : 4),
    child: Row(
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(tr(title), style: context.text.titleLarge)),
        ),
        if (action != null) TextButton(onPressed: onAction, child: Text(tr(action!))),
      ],
    ),
  );
}

/// A small coloured label, such as a warning level.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.tone, this.icon});
  final String text;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: tone.soft(context), borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 15, color: tone.strong(context)), const SizedBox(width: 5)],
        Flexible(
          child: Text(tr(text), style: context.text.labelMedium?.copyWith(color: tone.strong(context))),
        ),
      ],
    ),
  );
}

/// A rounded choice that can be switched on.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.floating = false,
  });

  final String label;
  final bool selected, floating;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colours, ink = selected ? Colors.white : c.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [if (floating) BoxShadow(color: c.shadow, blurRadius: 10, offset: const Offset(0, 2))],
        ),
        child: Material(
          color: selected ? c.brand : (floating ? c.surface : c.sunk),
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 19, color: ink), const SizedBox(width: 7)],
                  Flexible(
                    child: Text(tr(label), style: context.text.labelLarge?.copyWith(color: ink, fontSize: 14.5)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A message with an icon, for problems and empty states.
class Notice extends StatelessWidget {
  const Notice({
    super.key,
    required this.icon,
    required this.text,
    this.title,
    this.action,
    this.onAction,
    this.tone = Tone.slate,
  });

  final IconData icon;
  final String text;
  final String? title, action;
  final VoidCallback? onAction;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: tone.soft(context), borderRadius: BorderRadius.circular(20)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 24, color: tone.strong(context)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) Text(tr(title!), style: context.text.titleMedium),
              Text(tr(text), style: context.text.bodyMedium),
              if (action != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      textStyle: context.text.labelLarge,
                    ),
                    onPressed: onAction,
                    child: Text(tr(action!)),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A round button that floats on the map.
class MapButton extends StatelessWidget {
  const MapButton({super.key, required this.icon, required this.label, required this.onTap, this.on = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.colours;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: c.shadow, blurRadius: 12, offset: const Offset(0, 3))],
        ),
        child: Material(
          color: on ? c.brand : c.surface,
          shape: CircleBorder(side: context.dark ? BorderSide(color: c.line) : BorderSide.none),
          clipBehavior: Clip.antiAlias,
          child: Tooltip(
            message: tr(label),
            child: InkWell(
              onTap: onTap,
              child: SizedBox.square(
                dimension: 48,
                child: Icon(icon, size: 23, semanticLabel: tr(label), color: on ? Colors.white : c.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> showSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), child: child),
  ),
);

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => screen));

void snack(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(tr(text))));

/// Emergency numbers, checked against the Tamil Nadu disaster management directory.
const helplines = [
  ('112', 'All emergencies', Icons.emergency_rounded, Tone.red),
  ('108', 'Ambulance', Icons.medical_services_rounded, Tone.rose),
  ('101', 'Fire and rescue', Icons.local_fire_department_rounded, Tone.orange),
  ('1077', 'District disaster helpline', Icons.support_agent_rounded, Tone.blue),
  ('1070', 'State disaster helpline', Icons.account_balance_rounded, Tone.slate),
];

/// Opens the dialler with the number filled in. The person still presses call.
Future<void> call(BuildContext context, String number) {
  HapticFeedback.mediumImpact();
  return _open(context, Uri(scheme: 'tel', path: number), 'Could not open the dialler. Dial $number yourself.');
}

/// Opens the person's own SMS app with the text filled in. The person still presses send.
Future<void> sendText(BuildContext context, List<String> numbers, String text) => _open(
  context,
  Uri.parse('smsto:${numbers.join(',')}?body=${Uri.encodeComponent(text)}'),
  'Could not open your messages app.',
);

/// Opens WhatsApp, where the person picks who to send the text to.
Future<void> sendWhatsApp(BuildContext context, String text) =>
    _open(context, Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), 'Could not open WhatsApp.');

Future<void> _open(BuildContext context, Uri uri, String problem) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Exception {
    // Reported below.
  }
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(problem)));
}

/// The numbers to call, as a sheet.
Future<void> showHelplines(BuildContext context) => showSheet<void>(
  context,
  Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('Call for help'), style: context.text.headlineSmall),
        const SizedBox(height: 8),
        for (final (number, label, icon, tone) in helplines)
          ListRow(
            padding: const EdgeInsets.symmetric(vertical: 10),
            leading: IconTile(icon, tone: tone, size: 50),
            title: number,
            detail: label,
            trailing: const IconTile(Icons.call_rounded, solid: Solid.safe, size: 46),
            onTap: () => call(context, number),
          ),
      ],
    ),
  ),
);

/// A round, tinted icon with a short label under it.
class QuickAction extends StatelessWidget {
  const QuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone = Tone.blue,
    this.ring = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Tone tone;
  final bool ring;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: Column(
        children: [
          DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(19),
              border: ring ? Border.all(color: context.colours.brand, width: 2.5) : null,
            ),
            child: IconTile(icon, tone: tone, size: 56),
          ),
          const SizedBox(height: 7),
          Text(
            tr(label),
            textAlign: TextAlign.center,
            maxLines: 2,
            style: context.text.labelMedium?.copyWith(height: 1.2),
          ),
        ],
      ),
    ),
  );
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    required this.on,
    required this.onChanged,
    this.tone = Tone.blue,
    this.padding = const EdgeInsets.symmetric(vertical: 10),
  });
  final IconData icon;
  final String title;
  final String? detail;
  final bool on;
  final ValueChanged<bool> onChanged;
  final Tone tone;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListRow(
      padding: padding,
      leading: IconTile(icon, tone: on ? tone : Tone.slate, size: 44),
      title: title,
      detail: detail,
      maxLines: 4,
      onTap: () => onChanged(!on),
      trailing: Switch(value: on, onChanged: onChanged),
    ),
  );
}

/// The white sheet that rises over the map.
class MapSheet extends StatelessWidget {
  const MapSheet({
    super.key,
    required this.start,
    required this.smallest,
    required this.highest,
    required this.children,
    this.bottom = 24,
    this.controller,
  });

  final DraggableScrollableController? controller;

  /// Heights in logical pixels: when it opens, pulled right down, and pulled right up.
  final double start, smallest, highest;
  final List<Widget> children;

  /// Empty space under the last item.
  final double bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      double part(double pixels) => (pixels / box.maxHeight).clamp(0.1, 0.95);
      final c = context.colours;
      return DraggableScrollableSheet(
        controller: controller,
        initialChildSize: part(start),
        minChildSize: part(smallest),
        maxChildSize: max(part(start), part(highest)),
        snap: true,
        snapSizes: [if (part(start) > part(smallest) && part(start) < part(highest)) part(start)],
        builder: (context, controller) => DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: context.dark ? Border.all(color: c.line) : null,
            boxShadow: [BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, -4))],
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            clipBehavior: Clip.antiAlias,
            child: ListView(
              controller: controller,
              padding: EdgeInsets.fromLTRB(16, 10, 16, bottom),
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
                ...children,
              ],
            ),
          ),
        ),
      );
    },
  );
}
