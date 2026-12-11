import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/home/district_picker.dart';
import 'package:disaster_evacuation_app/features/home/home_sheet.dart';
import 'package:disaster_evacuation_app/features/journey/evac_plan.dart';
import 'package:disaster_evacuation_app/features/location/fix_location.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/map/map_icons.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/place_sheet.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The way back, and the danger being planned for.
class ChooseHeader extends ConsumerWidget {
  const ChooseHeader(this.hazard, {super.key});
  final Hazard hazard;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
    padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
    child: Row(
      children: [
        IconButton(
          tooltip: tr('Back'),
          onPressed: ref.read(choiceProvider.notifier).close,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        IconTile(hazard.icon, tone: hazard.tone, size: 38),
        const SizedBox(width: 12),
        Expanded(child: Text(tr(hazard.label), style: context.text.titleLarge)),
        TextButton(onPressed: () => showHazards(context), child: Text(tr('Change'))),
      ],
    ),
  );
}

/// What to do right now, then the best places to go, best first.
class ChooseSheet extends ConsumerStatefulWidget {
  const ChooseSheet({super.key, required this.start, required this.highest});
  final double start, highest;

  @override
  ConsumerState<ChooseSheet> createState() => _ChooseSheetState();
}

class _ChooseSheetState extends ConsumerState<ChooseSheet> {
  var _shown = 4;

  @override
  Widget build(BuildContext context) {
    final choice = ref.watch(choiceProvider);
    if (choice == null) return const SizedBox.shrink();
    final hazard = choice.hazard, where = ref.watch(locationProvider), plan = ref.watch(choicePlanProvider);
    final picked = ref.watch(pickedProvider);
    return Stack(
      children: [
        MapSheet(
          start: widget.start,
          smallest: 210,
          highest: widget.highest,
          bottom: 120 + MediaQuery.paddingOf(context).bottom,
          children: [
            _Advice(hazard),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(hazard == Hazard.medical ? 'Nearest hospitals' : 'Safe places near you'),
                    style: context.text.titleLarge,
                  ),
                ),
                SegmentedButton<TravelMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: [
                    ButtonSegment(
                      value: TravelMode.walk,
                      icon: const Icon(Icons.directions_walk_rounded),
                      tooltip: tr('Walk'),
                    ),
                    ButtonSegment(
                      value: TravelMode.drive,
                      icon: const Icon(Icons.directions_car_rounded),
                      tooltip: tr('Drive'),
                    ),
                  ],
                  selected: {choice.mode},
                  onSelectionChanged: (s) => ref.read(choiceProvider.notifier).setMode(s.first),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (where.point == null)
              Notice(
                icon: Icons.location_off_rounded,
                tone: Tone.amber,
                text:
                    '${tr(where.problem?.text ?? 'Your location is not known')}. '
                    '${tr('Choose your district to see places.')}',
                action: 'Choose district',
                onAction: () => pickDistrict(context),
              )
            else ...[
              if (where.chosen)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Notice(
                    icon: Icons.location_off_rounded,
                    tone: Tone.amber,
                    text: tr('These are measured from the middle of {0}, not from you.', [tr(where.district ?? '')]),
                    action: 'Use my location',
                    onAction: () => fixLocation(context, ref),
                  ),
                ),
              if (where.old && where.time != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Notice(
                    icon: Icons.location_off_rounded,
                    tone: Tone.amber,
                    text: tr('These are measured from where you were {0}. You may be somewhere else now.', [
                      agoText(where.time!),
                    ]),
                    action: 'Use my location',
                    onAction: () => fixLocation(context, ref),
                  ),
                ),
              ...switch (plan) {
                AsyncData(:final value?) => _results(value, choice, picked),
                AsyncError() => [
                  Notice(
                    icon: Icons.error_outline_rounded,
                    tone: Tone.red,
                    text: 'Could not work out the way. Move to safety using your own judgement, and call 112 for help.',
                    action: 'Try again',
                    onAction: () => ref.invalidate(evacPlanProvider),
                  ),
                ],
                _ => [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.6)),
                        const SizedBox(width: 14),
                        Text(tr('Checking the roads around you'), style: context.text.bodyLarge),
                      ],
                    ),
                  ),
                ],
              },
            ],
          ],
        ),
        if (picked != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colours.surface,
                boxShadow: [BoxShadow(color: context.colours.shadow, blurRadius: 16, offset: const Offset(0, -3))],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      if (hazard == Hazard.medical) ...[
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: Solid.sos, minimumSize: const Size(64, 58)),
                            onPressed: () => call(context, '108'),
                            icon: const Icon(Icons.call_rounded),
                            label: Text(tr('Call 108')),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        flex: hazard == Hazard.medical ? 1 : 2,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(64, 58),
                            textStyle: context.text.titleLarge?.copyWith(fontSize: 18),
                          ),
                          onPressed: () => startJourney(context, ref, picked.place, hazard: hazard, mode: choice.mode),
                          icon: const Icon(Icons.navigation_rounded),
                          label: Text('${tr('Start')} · ${durationText(picked.seconds)}'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _results(EvacPlan plan, Choice choice, Option? picked) {
    if (plan.options.isEmpty) {
      final danger = ref.read(dangerProvider).isNotEmpty;
      return [
        Notice(
          icon: Icons.block_rounded,
          tone: Tone.red,
          title: danger ? 'No safe way found' : 'No suitable place near you',
          text: choice.hazard.stay,
          action: 'Call 112',
          onAction: () => call(context, '112'),
        ),
      ];
    }
    return [
      if (!plan.byRoad)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Notice(
            icon: Icons.straighten_rounded,
            text: 'There are no saved roads here. Distances are estimates, and only the direction can be shown.',
          ),
        ),
      for (final (i, o) in plan.options.take(_shown).indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _OptionCard(
            o,
            plan.situation,
            best: i == 0,
            selected: o.place.id == picked?.place.id,
            onTap: () => ref.read(choiceProvider.notifier).pick(o.place),
          ),
        ),
      if (plan.options.length > _shown)
        TextButton(onPressed: () => setState(() => _shown += 6), child: Text(tr('Show more places'))),
      const SizedBox(height: 4),
      Text(
        tr('Places come from OpenStreetMap. SafeEvac cannot know if a building is open, full or damaged.'),
        style: context.text.bodySmall?.copyWith(color: context.muted),
      ),
    ];
  }
}

class _Advice extends StatelessWidget {
  const _Advice(this.hazard);
  final Hazard hazard;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Tone.amber.soft(context), borderRadius: BorderRadius.circular(20)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr(hazard.first), style: context.text.titleMedium?.copyWith(height: 1.35)),
        const SizedBox(height: 8),
        Text(tr(hazard.stay), style: context.text.bodyMedium),
      ],
    ),
  );
}

class _OptionCard extends StatelessWidget {
  const _OptionCard(this.option, this.situation, {required this.best, required this.selected, required this.onTap});
  final Option option;
  final Situation situation;
  final bool best, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final place = option.place, c = context.colours, why = reasons(place, situation);
    final quiet = selected ? HeroCard.quiet : c.muted, strong = selected ? Colors.white : c.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(color: selected ? c.hero : c.sunk, borderRadius: BorderRadius.circular(20)),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconTile(place.kind.icon, solid: place.kind.solid),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              place.title,
                              style: context.text.titleMedium?.copyWith(color: strong),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${tr(place.kind.label)} · ${distanceText(option.metres)}',
                              style: context.text.bodyMedium?.copyWith(color: quiet),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TravelTime(option, colour: strong),
                    ],
                  ),
                  if (selected) ...[
                    if (best || why.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (best) const Pill('Best choice', tone: Tone.blue, icon: Icons.star_rounded),
                          for (final reason in why) Pill(reason, tone: Tone.green, icon: Icons.check_rounded),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(tr(place.trust), style: context.text.bodySmall?.copyWith(color: quiet)),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: Colors.white),
                          onPressed: () => showPlace(context, place, hazard: situation.hazard),
                          child: Text(tr('Details')),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
