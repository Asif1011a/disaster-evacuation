import 'dart:math';

import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/family/check_in.dart';
import 'package:disaster_evacuation_app/features/journey/journey.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

IconData turnIcon(Turn turn) => switch (turn) {
  Turn.start || Turn.straight => Icons.straight_rounded,
  Turn.slightLeft => Icons.turn_slight_left_rounded,
  Turn.left => Icons.turn_left_rounded,
  Turn.sharpLeft => Icons.turn_sharp_left_rounded,
  Turn.slightRight => Icons.turn_slight_right_rounded,
  Turn.right => Icons.turn_right_rounded,
  Turn.sharpRight => Icons.turn_sharp_right_rounded,
  Turn.uTurn => Icons.u_turn_left_rounded,
  Turn.arrive => Icons.flag_rounded,
};

/// Asks before ending directions, so the back button cannot end them by accident.
Future<void> confirmEnd(BuildContext context, WidgetRef ref) async {
  if (ref.read(journeyProvider)?.status != JourneyStatus.going) return ref.read(journeyProvider.notifier).stop();
  final end = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('End directions?'), style: context.text.headlineSmall),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Keep going'))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('End'))),
      ],
    ),
  );
  if (end ?? false) ref.read(journeyProvider.notifier).stop();
}

/// The next instruction, above the map.
class DirectionBanner extends ConsumerWidget {
  const DirectionBanner(this.journey, {super.key});
  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final where = ref.watch(locationProvider), here = where.point, place = journey.place;
    final p = journey.progress;
    final colour = switch (journey.status) {
      JourneyStatus.noSafeWay => Solid.sos,
      JourneyStatus.arrived => const Color(0xFF0B7A3B),
      _ => context.colours.hero,
    };
    final toPlace = here?.bearingTo(place.point) ?? 0;
    final (Widget icon, String big, String small) = switch (journey.status) {
      JourneyStatus.finding => (
        const SizedBox.square(dimension: 34, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3.4)),
        tr('Finding the safest way'),
        tr('On the roads saved in this phone'),
      ),
      JourneyStatus.noSafeWay => (
        const Icon(Icons.block_rounded, size: 46),
        tr('No safe way'),
        tr('Every road to this place crosses a danger area. Choose another place.'),
      ),
      JourneyStatus.directionOnly => (
        Transform.rotate(
          angle: (toPlace - (where.heading ?? 0)) * pi / 180,
          child: const Icon(Icons.navigation_rounded, size: 48),
        ),
        tr('Head ${compassWord(toPlace)}'),
        '${tr('No saved roads here.')} '
            '${here == null ? '' : tr('{0} in a straight line.', [distanceText(here.distanceTo(place.point))])}',
      ),
      JourneyStatus.arrived => (const Icon(Icons.check_circle_rounded, size: 48), tr('You have arrived'), place.title),
      JourneyStatus.going => (
        Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(color: context.colours.brand, borderRadius: BorderRadius.circular(20)),
          child: Icon(turnIcon(p!.next.turn), size: 50),
        ),
        distanceText(p.toNext),
        p.next.turn == Turn.arrive ? place.title : p.next.instruction,
      ),
    };
    final then = p?.then;
    final soon = journey.status == JourneyStatus.going && then != null && p!.toNext < 150;
    return AppCard(
      colour: colour,
      padding: EdgeInsets.zero,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: IconTheme.merge(
          data: const IconThemeData(color: Colors.white),
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                  child: Row(
                    children: [
                      SizedBox(width: 66, child: Center(child: icon)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(big, style: context.text.headlineMedium?.copyWith(color: Colors.white)),
                            const SizedBox(height: 2),
                            Text(
                              small,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (soon)
                  Container(
                    color: Colors.white.withValues(alpha: 0.09),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    child: Row(
                      children: [
                        Text(tr('Then'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                        const SizedBox(width: 8),
                        Icon(turnIcon(then.turn), size: 22),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            then.turn == Turn.arrive ? tr('you arrive') : then.road,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Time left and the buttons used on the way, below the map.
class JourneyControls extends ConsumerWidget {
  const JourneyControls(this.journey, {super.key});
  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colours;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: context.dark ? Border.all(color: c.line) : null,
        boxShadow: [BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, -4))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
            child: journey.status == JourneyStatus.arrived ? _Arrived(journey) : _Going(journey),
          ),
        ),
      ),
    );
  }
}

/// Goes off twice a minute, so the arrival time keeps moving while the user stands still.
final _clockProvider = StreamProvider.autoDispose<int>((ref) => Stream.periodic(const Duration(seconds: 30), (n) => n));

class _Going extends ConsumerWidget {
  const _Going(this.journey);
  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_clockProvider);
    final p = journey.progress, going = journey.status == JourneyStatus.going;
    final closer = journey.status == JourneyStatus.finding ? null : journey.closer;
    final voice = ref.watch(settingsProvider.select((s) => s.voice)), walking = journey.mode == TravelMode.walk;
    final chosen = ref.watch(locationProvider.select((l) => l.chosen));
    final arrive = p == null ? null : DateTime.now().add(Duration(seconds: p.secondsLeft.round()));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (chosen)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              tr('This route starts in the middle of your district. Turn on location to be guided from where you are.'),
              style: context.text.bodySmall?.copyWith(color: Tone.amber.strong(context)),
            ),
          ),
        if (closer != null) ...[
          _Closer(closer, canStay: going),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p == null ? journey.place.title : durationText(p.secondsLeft),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.headlineMedium?.copyWith(color: going ? Tone.green.strong(context) : null),
                  ),
                  Text(
                    p == null || arrive == null
                        ? tr(journey.place.kind.label)
                        : '${distanceText(p.metresLeft)} · ${DateFormat('h:mm a').format(arrive)}',
                    style: context.text.bodyLarge?.copyWith(color: context.muted),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: tr(voice ? 'Turn voice off' : 'Turn voice on'),
              style: _round(context),
              onPressed: () {
                ref.read(settingsProvider.notifier).change((s) => s.copyWith(voice: !voice));
                voice ? ref.read(voiceProvider).stop() : ref.read(journeyProvider.notifier).repeat();
              },
              icon: Icon(voice ? Icons.volume_up_rounded : Icons.volume_off_rounded),
            ),
            const SizedBox(width: 6),
            IconButton.filledTonal(
              tooltip: tr(walking ? 'Switch to driving' : 'Switch to walking'),
              style: _round(context),
              onPressed: () => ref.read(journeyProvider.notifier).setMode(walking ? TravelMode.drive : TravelMode.walk),
              icon: Icon(walking ? Icons.directions_walk_rounded : Icons.directions_car_rounded),
            ),
          ],
        ),
        // One decision at a time: the offer has its own buttons.
        if (!going || closer == null) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              if (going) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _blocked(context, ref),
                    icon: Icon(Icons.remove_road_rounded, color: Tone.red.strong(context)),
                    label: Text(tr('Road blocked')),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: going ? Solid.sos : null),
                  onPressed: () => confirmEnd(context, ref),
                  child: Text(tr(journey.status == JourneyStatus.noSafeWay ? 'Choose another' : 'End')),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  static ButtonStyle _round(BuildContext context) => IconButton.styleFrom(
    backgroundColor: context.colours.sunk,
    foregroundColor: context.colours.ink,
    minimumSize: const Size.square(50),
  );

  /// Marks a danger spot a little way ahead on the route. The journey then finds a way around it.
  void _blocked(BuildContext context, WidgetRef ref) {
    final plan = journey.plan, progress = journey.progress;
    if (plan == null || progress == null) return;
    const ahead = 60.0;
    var left = progress.along + ahead;
    var spot = plan.points.last;
    for (var i = 1; i < plan.points.length; i++) {
      final step = plan.points[i - 1].distanceTo(plan.points[i]);
      if (left <= step) {
        spot = plan.points[i - 1].move(left, plan.points[i - 1].bearingTo(plan.points[i]));
        break;
      }
      left -= step;
    }
    markDanger(ref, spot, 35, 'Road blocked');
    snack(context, 'Marked as blocked on this phone. Finding a way around it.');
  }
}

/// Offers another safe place after a danger made the way much longer. The user decides.
class _Closer extends ConsumerWidget {
  const _Closer(this.closer, {required this.canStay});
  final Option closer;

  /// False when no safe way to the chosen place is left.
  final bool canStay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const button = Size(0, 48);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: Tone.green.soft(context), borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  IconTile(closer.place.kind.icon, solid: Solid.safe),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (text, style) in [
                          (tr('Closer safe place'), context.text.bodySmall?.copyWith(color: Tone.green.strong(context))),
                          (closer.place.title, context.text.titleMedium),
                          ('${durationText(closer.seconds)} · ${distanceText(closer.metres)}', context.text.bodyMedium),
                        ])
                          Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (canStay) ...[
                    Expanded(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: button,
                          foregroundColor: Tone.green.strong(context),
                        ),
                        onPressed: ref.read(journeyProvider.notifier).keepGoing,
                        child: Text(tr('Keep going')),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Solid.safe, minimumSize: button),
                      onPressed: ref.read(journeyProvider.notifier).goCloser,
                      child: Text(tr('Go there')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Arrived extends ConsumerWidget {
  const _Arrived(this.journey);
  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void finish({required bool open}) {
      ref.read(placeReportsProvider.notifier).set(journey.place, open: open);
      ref.read(journeyProvider.notifier).stop();
      if (open) ref.read(choiceProvider.notifier).close();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Solid.safe),
          onPressed: () => showCheckIn(context),
          icon: const Icon(Icons.how_to_reg_rounded),
          label: Text(tr("Tell my family I'm safe")),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(onPressed: () => finish(open: false), child: Text(tr("It's closed"))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(onPressed: () => finish(open: true), child: Text(tr("I'm inside"))),
            ),
          ],
        ),
      ],
    );
  }
}
