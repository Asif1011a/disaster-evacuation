import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_screen.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/home/home_sheet.dart';
import 'package:disaster_evacuation_app/features/home/location_sheet.dart';
import 'package:disaster_evacuation_app/features/journey/evac_plan.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The danger the home screen gives an answer for.
final homeHazardProvider = NotifierProvider<HomeHazard, Hazard>(HomeHazard.new);

class HomeHazard extends Notifier<Hazard> {
  /// An official warning decides first. Without one it starts with flood.
  @override
  Hazard build() =>
      ref.watch(alertsHereProvider.select((a) => a.map((a) => a.hazard).nonNulls.firstOrNull)) ?? Hazard.flood;
  void pick(Hazard hazard) => state = hazard;
}

final nearestSafeProvider = Provider.autoDispose<AsyncValue<EvacPlan?>>(
  (ref) => ref.watch(evacPlanProvider((hazard: ref.watch(homeHazardProvider), mode: TravelMode.walk))),
);

/// The way to the nearest safe place, drawn on the home map. Only from a position the phone is sure of.
final nearestWayProvider = FutureProvider.autoDispose<(Place, RoutePlan)?>((ref) async {
  final option = ref.watch(nearestSafeProvider).value?.options.firstOrNull;
  final hazard = ref.watch(homeHazardProvider), danger = ref.watch(dangerProvider);
  final sure = ref.watch(locationProvider.select((l) => l.exact && !l.old));
  final here = ref.read(locationProvider).point;
  if (option == null || here == null || !sure || !option.byRoad) return null;
  final plan = await ref
      .read(roadsProvider)
      .route(here, option.place.point, RouteOptions(flood: hazard == Hazard.flood, avoid: danger));
  return plan == null ? null : (option.place, plan);
});

/// Whether there is an official warning here, in one line.
class StatusLine extends ConsumerWidget {
  const StatusLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final where = ref.watch(locationProvider), here = ref.watch(alertsHereProvider);
    final snapshot = ref.watch(alertsProvider).value, checked = snapshot?.checked;
    void location() => showLocationSheet(context);
    void alerts() => ref.read(tabProvider.notifier).open(AppTab.alerts);
    final alert = here.firstOrNull;
    final (IconData icon, Color colour, String title, String detail, VoidCallback onTap) = where.point == null
        ? where.problem == LocationProblem.rough
              ? (
                  Icons.location_searching_rounded,
                  const Color(0xFFB86E00),
                  tr('Location not clear'),
                  tr('Your phone is only guessing where you are'),
                  location,
                )
              : (
                  Icons.location_on_rounded,
                  context.colours.brand,
                  tr('Set your location'),
                  tr('Needed for warnings and directions'),
                  location,
                )
        : alert != null
        ? (
            alert.hazard?.icon ?? Icons.warning_rounded,
            alert.level.solid,
            tr(alert.type),
            [
              tr(alert.level.label),
              tr('until {0}', [alertTime(alert.ends)]),
              if (here.length > 1) tr('{0} warnings here', [here.length]),
            ].join(' · '),
            () => push<void>(context, AlertScreen(alert)),
          )
        : where.old && where.time != null
        ? (
            Icons.location_off_rounded,
            const Color(0xFFB86E00),
            tr('Are you still here?'),
            tr('You were here {0}. Tap to update', [agoText(where.time!)]),
            location,
          )
        : checked == null
        ? (
            Icons.cloud_off_rounded,
            const Color(0xFF64748B),
            tr('Warnings not checked yet'),
            tr('If you see danger, act on it. Do not wait for a warning.'),
            alerts,
          )
        : snapshot!.failed && DateTime.now().difference(checked).inHours >= 1
        ? (
            Icons.cloud_off_rounded,
            const Color(0xFFB86E00),
            tr('Warnings may be out of date'),
            tr('Warnings last checked {0}', [agoText(checked)]),
            alerts,
          )
        : (
            Icons.gpp_good_rounded,
            Solid.safe,
            tr('No warnings here'),
            tr('Official warnings, checked {0}', [agoText(checked)]),
            alerts,
          );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
            child: where.searching && where.point == null
                ? const Padding(
                    padding: EdgeInsets.all(13),
                    child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
                  )
                : Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.headlineSmall?.copyWith(fontSize: 20),
                ),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium?.copyWith(color: context.muted, height: 1.25),
                ),
              ],
            ),
          ),
          const Chevron(),
        ],
      ),
    );
  }
}

/// The nearest safe place and how long it takes to walk there.
class AnswerCard extends ConsumerWidget {
  const AnswerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final where = ref.watch(locationProvider), hazard = ref.watch(homeHazardProvider);
    final plan = ref.watch(nearestSafeProvider), option = plan.value?.options.firstOrNull;
    final known = where.point != null;
    final quiet = context.text.bodyMedium?.copyWith(color: HeroCard.quiet, height: 1.3);
    final caution = where.chosen
        ? tr('From the middle of your district, not from you')
        : where.old && where.time != null
        ? tr('From where you were {0}', [agoText(where.time!)])
        : switch (option?.place.kind) {
            PlaceKind.school || PlaceKind.college || PlaceKind.hall || PlaceKind.shelter => tr('Not confirmed open'),
            _ => null,
          };
    return HeroCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: () {
        HapticFeedback.lightImpact();
        known ? showSafePlaces(context, ref, hazard) : showHazards(context);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(hazard.icon, size: 17, color: HeroCard.quiet),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${tr(hazard.label)} · ${tr(hazard == Hazard.medical ? 'Nearest hospital' : 'Nearest safe place')}',
                  maxLines: 2,
                  style: quiet,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            option?.place.title ??
                tr(
                  !known
                      ? 'Find a safe place'
                      : plan.isLoading
                      ? 'Checking the roads around you'
                      : 'No suitable place near you',
                ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.text.titleLarge?.copyWith(color: Colors.white, fontSize: 19),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: option == null
                    ? Text(tr('Safe places are different for each danger.'), style: quiet)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 7,
                            children: [
                              const Icon(Icons.directions_walk_rounded, size: 23, color: Colors.white),
                              Text(
                                '${option.byRoad ? '' : '~'}${durationText(option.seconds)}',
                                style: context.text.headlineMedium?.copyWith(color: Colors.white),
                              ),
                              Text(distanceText(option.metres), style: quiet),
                            ],
                          ),
                          if (caution != null)
                            Text(caution, style: context.text.bodySmall?.copyWith(color: HeroCard.quiet)),
                        ],
                      ),
              ),
              const SizedBox(width: 10),
              Container(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 82),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(color: context.colours.brand, borderRadius: BorderRadius.circular(24)),
                child: plan.isLoading && known
                    ? const Center(
                        widthFactor: 1,
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(tr('Go'), style: context.text.titleLarge?.copyWith(color: Colors.white)),
                          const SizedBox(width: 5),
                          const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 21),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Switches the answer to another danger.
class HazardChips extends ConsumerWidget {
  const HazardChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(homeHazardProvider), warned = {for (final a in ref.watch(alertsHereProvider)) ?a.hazard};
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final h in [...warned, ...Hazard.values.where((h) => !warned.contains(h))])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _Chip(h, selected: h == now, onTap: () => ref.read(homeHazardProvider.notifier).pick(h)),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.hazard, {required this.selected, required this.onTap});
  final Hazard hazard;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = hazard.tone, ink = selected ? Colors.white : tone.strong(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? context.colours.hero : tone.soft(context),
        shape: StadiumBorder(
          side: selected && context.dark ? BorderSide(color: tone.strong(context)) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(hazard.icon, size: 19, color: ink),
                const SizedBox(width: 7),
                Text(tr(hazard.label), style: context.text.labelLarge?.copyWith(color: ink, fontSize: 14.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
