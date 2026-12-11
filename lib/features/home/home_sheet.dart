import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/family/check_in.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/map/map_icons.dart';
import 'package:disaster_evacuation_app/features/me/readiness.dart';
import 'package:disaster_evacuation_app/features/me/saved_places.dart';
import 'package:disaster_evacuation_app/features/places/nearest_help.dart';
import 'package:disaster_evacuation_app/features/places/place_sheet.dart';
import 'package:disaster_evacuation_app/features/places/report_screen.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:disaster_evacuation_app/features/weather/day_risk.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class HomeSheet extends ConsumerWidget {
  const HomeSheet({super.key, required this.start, required this.highest, this.controller});
  final DraggableScrollableController? controller;
  final double start, highest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(readinessProvider);
    return MapSheet(
      start: start,
      smallest: 106,
      highest: highest,
      controller: controller,
      children: [
        const _SafePlaceButton(),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (icon, label, tone, onTap) in [
              (Icons.call_rounded, 'Call', Tone.red, () => showHelplines(context)),
              (Icons.how_to_reg_rounded, "I'm safe", Tone.green, () => showCheckIn(context)),
              (
                Icons.add_alert_rounded,
                'Report',
                Tone.amber,
                () => openReport(context, ref.read(locationProvider).point),
              ),
              (
                Icons.medical_services_rounded,
                'First aid',
                Tone.blue,
                () => ref.read(tabProvider.notifier).open(AppTab.learn),
              ),
            ])
              Expanded(
                child: QuickAction(icon: icon, label: label, tone: tone, onTap: onTap),
              ),
          ],
        ),
        const _NearestHelp(),
        const _Today(),
        const _MyPlaces(),
        if (ready.done < ready.total) ...[
          const SizedBox(height: 26),
          AppCard(
            colour: context.colours.sunk,
            onTap: () => ref.read(tabProvider.notifier).open(AppTab.me),
            child: Row(
              children: [
                ReadyRing(ready, size: 54),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Get ready'), style: context.text.titleMedium),
                      Text(
                        tr('{0} of {1} steps done', [ready.done, ready.total]),
                        style: context.text.bodyMedium?.copyWith(color: context.muted),
                      ),
                    ],
                  ),
                ),
                const Chevron(),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        Text(
          tr('SafeEvac does not replace official warnings. Follow the police, district officials and 112.'),
          textAlign: TextAlign.center,
          style: context.text.bodySmall?.copyWith(color: context.muted),
        ),
      ],
    );
  }
}

class _SafePlaceButton extends StatelessWidget {
  const _SafePlaceButton();

  @override
  Widget build(BuildContext context) => Material(
    color: context.colours.brand,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        showHazards(context);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.directions_run_rounded, color: Colors.white, size: 27),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                tr('Find a safe place'),
                style: context.text.titleLarge?.copyWith(color: Colors.white, fontSize: 19),
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white),
          ],
        ),
      ),
    ),
  );
}

/// Asks what is happening. The answer changes the advice, the places and the route.
Future<void> showHazards(BuildContext context) => showSheet<void>(
  context,
  Consumer(
    builder: (context, ref, _) {
      final warned = {for (final a in ref.watch(alertsHereProvider)) ?a.hazard};
      final hazards = [
        ...warned,
        for (final h in Hazard.values)
          if (!warned.contains(h)) h,
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr("What's happening?"), style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            tr('Safe places are different for each danger.'),
            style: context.text.bodyMedium?.copyWith(color: context.muted),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final h in hazards)
                    SizedBox(
                      width: width,
                      child: AppCard(
                        colour: warned.contains(h) ? Tone.red.soft(context) : context.colours.sunk,
                        padding: const EdgeInsets.all(12),
                        onTap: () => showSafePlaces(context, ref, h),
                        child: Row(
                          children: [
                            IconTile(h.icon, tone: h.tone, size: 44),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(tr(h.label), style: context.text.titleMedium),
                                  ),
                                  if (warned.contains(h))
                                    Text(
                                      tr('Warning here'),
                                      style: context.text.bodySmall?.copyWith(color: Tone.red.strong(context)),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );
    },
  ),
);

extension HazardTone on Hazard {
  Tone get tone => switch (this) {
    Hazard.flood || Hazard.tsunami || Hazard.cyclone => Tone.blue,
    Hazard.fire => Tone.orange,
    Hazard.earthquake || Hazard.landslide => Tone.amber,
    Hazard.gasLeak => Tone.slate,
    Hazard.medical => Tone.rose,
  };
}

class _NearestHelp extends ConsumerWidget {
  const _NearestHelp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final help = ref.watch(nearestHelpProvider).value;
    if (help == null || help.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Nearest help', top: 22),
        for (final o in help)
          ListRow(
            padding: const EdgeInsets.symmetric(vertical: 9),
            leading: IconTile(o.place.kind.icon, tone: o.place.kind.tone),
            title: o.place.title,
            detail: '${tr(o.place.kind.label)} · ${distanceText(o.metres)}',
            trailing: TravelTime(o),
            onTap: () => showPlace(context, o.place),
          ),
      ],
    );
  }
}

/// The weather and what it could do in the next 24 hours.
class _Today extends ConsumerWidget {
  const _Today();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weather = ref.watch(weatherProvider).value;
    if (weather == null) return const SizedBox.shrink();
    final risks = risksToday(weather, DateTime.now()), level = overall(risks);
    final worst = risks.where((r) => r.level == level && level != RiskLevel.low).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Next 24 hours'),
        AppCard(
          colour: context.colours.sunk,
          onTap: () => ref.read(tabProvider.notifier).open(AppTab.alerts),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(sky(weather.code).$1, color: skyColour(weather.code), size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${weather.temperature.round()}° ${tr(sky(weather.code).$2)}',
                          style: context.text.titleLarge,
                        ),
                        Text(
                          tr('Feels like {0}°', [weather.feels.round()]),
                          style: context.text.bodyMedium?.copyWith(color: context.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Pill('${level.label} risk', tone: level.tone),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final r in risks)
                    Expanded(
                      child: Column(
                        children: [
                          Icon(r.icon, size: 22, color: r.level.tone.strong(context)),
                          const SizedBox(height: 4),
                          FittedBox(child: Text(r.value, style: context.text.labelMedium)),
                          Text(tr(r.name), style: context.text.bodySmall?.copyWith(color: context.muted)),
                        ],
                      ),
                    ),
                ],
              ),
              if (worst != null) ...[
                const SizedBox(height: 14),
                Text(tr(worst.advice), style: context.text.bodyMedium),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MyPlaces extends ConsumerWidget {
  const _MyPlaces();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(settingsProvider.select((s) => s.saved));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('My places', action: saved.isEmpty ? null : 'Add', onAction: () => addSavedPlace(context, ref)),
        if (saved.isEmpty)
          ListRow(
            padding: EdgeInsets.zero,
            leading: const IconTile(Icons.add_location_alt_rounded, tone: Tone.slate),
            title: 'Add home, work or school',
            detail: 'See official warnings there and get directions fast',
            trailing: const Chevron(),
            onTap: () => addSavedPlace(context, ref),
          )
        else
          for (final place in saved) SavedPlaceRow(place, padding: const EdgeInsets.symmetric(vertical: 8)),
      ],
    );
  }
}
