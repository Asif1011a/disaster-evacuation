import 'dart:async';

import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/me/medical_id.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:disaster_evacuation_app/features/sos/sos_message.dart';
import 'package:disaster_evacuation_app/features/sos/sos_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final sosOnProvider = Provider<bool>((ref) {
  final s = ref.watch(sosProvider);
  return s.sending != null || s.siren || s.torch;
});

class SosScreen extends ConsumerStatefulWidget {
  const SosScreen({super.key});

  @override
  ConsumerState<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends ConsumerState<SosScreen> {
  var _need = SosNeed.rescue;
  var _people = 1;

  String get _text {
    final name = ref.read(settingsProvider).name, where = ref.read(locationProvider);
    final group = _people > 1 ? ' ${tr('We are {0} people.', [_people])}' : '';
    return '${helpText(name, _need, where)}$group';
  }

  /// Everything at once: siren, flashing torch, Bluetooth SOS, and a text to the family ready to send.
  Future<void> _everything() async {
    HapticFeedback.heavyImpact();
    final contacts = ref.read(settingsProvider).phones;
    await ref.read(sosProvider.notifier).everything(_need, _people);
    if (mounted && contacts.isNotEmpty) await sendText(context, contacts, _text);
  }

  void _changed() {
    if (ref.read(sosProvider).sending != null) ref.read(sosProvider.notifier).send(_need, _people);
  }

  @override
  Widget build(BuildContext context) {
    final sos = ref.watch(sosProvider), on = ref.watch(sosOnProvider), notifier = ref.read(sosProvider.notifier);
    final where = ref.watch(locationProvider);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(tr('SOS'), style: context.text.displaySmall),
          const SizedBox(height: 16),
          HeroCard(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
            child: Column(
              children: [
                HoldButton(on: on, onHeld: _everything, onStop: notifier.stopAll),
                const SizedBox(height: 14),
                Text(
                  tr(
                    on ? 'Your phone is calling for help. Tap the button to stop.' : 'Starts the siren, flashes the torch, sends SOS to phones nearby and prepares a text to your family.',
                  ),
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium?.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
          if (sos.problem case final problem?) ...[
            const SizedBox(height: 14),
            Notice(icon: Icons.error_outline_rounded, text: problem, tone: Tone.red),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              for (final (number, label) in const [('112', 'Emergency'), ('108', 'Ambulance')]) ...[
                if (number == '108') const SizedBox(width: 10),
                Expanded(
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => call(context, number),
                    child: Row(
                      children: [
                        const IconTile(Icons.call_rounded, solid: Solid.safe),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(number, style: context.text.headlineSmall),
                              FittedBox(
                                child: Text(tr(label), style: context.text.bodySmall?.copyWith(color: context.muted)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SectionTitle('What do you need?'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final need in SosNeed.values)
                      if (need != SosNeed.safe)
                        ChoicePill(
                          label: need.label,
                          icon: need.icon,
                          selected: need == _need,
                          onTap: () {
                            setState(() => _need = need);
                            _changed();
                          },
                        ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: Text(tr('People, including you'), style: context.text.titleMedium)),
                    for (final (step, icon, label) in const [
                      (-1, Icons.remove_rounded, 'One less'),
                      (1, Icons.add_rounded, 'One more'),
                    ]) ...[
                      if (step > 0)
                        SizedBox(
                          width: 46,
                          child: Text('$_people', textAlign: TextAlign.center, style: context.text.headlineSmall),
                        ),
                      IconButton.filledTonal(
                        tooltip: tr(label),
                        style: IconButton.styleFrom(
                          backgroundColor: context.colours.sunk,
                          foregroundColor: context.colours.ink,
                          minimumSize: const Size.square(46),
                        ),
                        onPressed: _people + step < 1 || _people + step > 99
                            ? null
                            : () {
                                setState(() => _people += step);
                                _changed();
                              },
                        icon: Icon(icon),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => sendText(context, ref.read(settingsProvider).phones, _text),
                        icon: const Icon(Icons.sms_rounded),
                        label: Text(tr('Text')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => sendWhatsApp(context, _text),
                        icon: const Icon(Icons.chat_rounded),
                        label: const Text('WhatsApp'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SectionTitle('No network?'),
          // Also shown at the top, but these switches are too far down to see it there.
          if (sos.problem case final problem?) ...[
            Notice(icon: Icons.error_outline_rounded, text: problem, tone: Tone.red),
            const SizedBox(height: 10),
          ],
          RowGroup(
            children: [
              for (final (icon, title, detail, active, set) in [
                (
                  Icons.bluetooth_searching_rounded,
                  'Send SOS to nearby phones',
                  sos.sending == null
                      ? 'Phones with SafeEvac can see it and pass it on'
                      : sos.sending!.point == null
                      ? 'Sending, without your position'
                      : where.old
                      ? 'Sending, with your last known position'
                      : 'Sending, with your position',
                  sos.sending != null,
                  ({required bool on}) => on ? notifier.send(_need, _people) : notifier.stopSending(),
                ),
                (
                  Icons.hearing_rounded,
                  'Listen for people who need help',
                  'Shows SOS messages from phones near you',
                  sos.listening,
                  notifier.listen,
                ),
                (
                  Icons.campaign_rounded,
                  'Loud siren',
                  'Helps rescuers find you. Pause it now and then to listen.',
                  sos.siren,
                  notifier.siren,
                ),
                (
                  Icons.flashlight_on_rounded,
                  'Flash SOS with the torch',
                  'Can be seen from far away at night',
                  sos.torch,
                  notifier.torch,
                ),
              ])
                SwitchRow(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  icon: icon,
                  title: title,
                  detail: detail,
                  on: active,
                  tone: Tone.red,
                  onChanged: (on) => set(on: on),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            tr(
              'Bluetooth reaches about 15 metres, and less through walls or rubble. It only reaches phones with '
              'SafeEvac, so use the siren too.',
            ),
            style: context.text.bodySmall?.copyWith(color: context.muted),
          ),
          if ((sos.bluetooth && sos.problem == null) || sos.heard.isNotEmpty) ...[
            const SectionTitle('SOS from nearby phones'),
            if (sos.heard.isEmpty)
              const Notice(icon: Icons.hearing_rounded, text: 'None heard yet. Keep this on and walk around slowly.')
            else ...[
              for (final h in sos.heard)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: _Heard(h, where.exact ? where.point : null)),
              Text(
                tr('Nobody has checked who sent these. Be careful, and tell 112 what you see.'),
                style: context.text.bodySmall?.copyWith(color: context.muted),
              ),
            ],
          ],
          const SizedBox(height: 26),
          const MedicalCard(),
        ],
      ),
    );
  }
}

/// The big red button. It must be held, so it cannot go off in a pocket.
class HoldButton extends StatefulWidget {
  const HoldButton({super.key, required this.on, required this.onHeld, required this.onStop});
  final bool on;
  final VoidCallback onHeld, onStop;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with TickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(vsync: this, duration: const Duration(seconds: 2))
    ..addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      _hold.reset();
      widget.onHeld();
    });
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    if (widget.on) _pulse.repeat();
  }

  @override
  void didUpdateWidget(HoldButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.on == oldWidget.on) return;
    widget.on ? _pulse.repeat() : _pulse.reset();
  }

  @override
  void dispose() {
    _hold.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _release() {
    if (_hold.isAnimating) _hold.reverse();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr(widget.on ? 'Stop SOS' : 'Start SOS'),
    // Screen readers activate with a double tap, which is already deliberate.
    onTap: widget.on ? widget.onStop : widget.onHeld,
    excludeSemantics: true,
    child: GestureDetector(
      onTapDown: (_) {
        if (widget.on) return;
        HapticFeedback.mediumImpact();
        _hold.forward();
      },
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      onTap: widget.on ? widget.onStop : null,
      child: AnimatedBuilder(
        animation: Listenable.merge([_hold, _pulse]),
        builder: (context, _) => CustomPaint(
          painter: _Rings(hold: _hold.value, pulse: widget.on ? _pulse.value : null),
          child: SizedBox.square(
            dimension: 216,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 124,
                  height: 49,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.on ? tr('Stop') : 'SOS',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 44,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr(widget.on ? 'SOS is on' : 'Hold for 2 seconds'),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Rings extends CustomPainter {
  const _Rings({required this.hold, required this.pulse});
  final double hold;
  final double? pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero), full = size.width / 2;
    final soft = Paint()..color = Solid.sos.withValues(alpha: 0.26);
    if (pulse case final p?) {
      for (final shift in const [0.0, 0.5]) {
        final t = (p + shift) % 1;
        canvas.drawCircle(
          centre,
          full * (0.74 + 0.26 * t),
          Paint()..color = Solid.sos.withValues(alpha: 0.55 * (1 - t)),
        );
      }
    } else {
      canvas
        ..drawCircle(centre, full, soft)
        ..drawCircle(centre, full * 0.87, soft);
    }
    canvas.drawCircle(centre, full * 0.74, Paint()..color = Solid.sos);
    if (hold > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: full * 0.87),
        -1.5708,
        6.2832 * hold,
        false,
        Paint()
          ..color = Solid.sos
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 10,
      );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.hold != hold || old.pulse != pulse;
}

class _Heard extends ConsumerWidget {
  const _Heard(this.heard, this.me);
  final HeardSos heard;
  final GeoPoint? me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = heard.message, point = m.point, safe = m.need == SosNeed.safe;
    final from = point == null || me == null
        ? null
        : '${distanceText(me!.distanceTo(point))} ${tr(compassWord(me!.bearingTo(point)))}';
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListRow(
            padding: EdgeInsets.zero,
            leading: IconTile(m.need.icon, solid: safe ? Solid.safe : Solid.sos, size: 50),
            title: '${tr(m.need.label)} · ${m.people} ${tr(m.people == 1 ? 'person' : 'people')}',
            detail: [
              ?from,
              tr(heard.closeness),
              agoText(m.sent),
              if (m.battery case final b?) tr('battery {0}%', [b]),
            ].join(' · '),
            maxLines: 3,
          ),
          if (point != null && !safe) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => startJourney(
                context,
                ref,
                Place(
                  kind: PlaceKind.open,
                  name: 'SOS: ${m.need.label}',
                  point: point,
                  district: '',
                  height: 0,
                  seaKm: 999,
                ),
              ),
              icon: const Icon(Icons.navigation_rounded),
              label: Text(tr('Directions to them')),
            ),
          ],
        ],
      ),
    );
  }
}
