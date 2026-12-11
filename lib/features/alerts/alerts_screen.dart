import 'dart:math';

import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/app/widgets.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:disaster_evacuation_app/features/weather/day_risk.dart';
import 'package:disaster_evacuation_app/features/weather/weather_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// "5:55 PM" today, "11 Dec, 5:55 PM" on other days.
String alertTime(DateTime time) {
  final now = DateTime.now();
  final today = time.year == now.year && time.month == now.month && time.day == now.day;
  return DateFormat(today ? 'h:mm a' : 'd MMM, h:mm a').format(time);
}

/// Official warnings first, then the forecast and recent earthquakes.
class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(alertsProvider).value, here = ref.watch(alertsHereProvider);
    final where = ref.watch(locationProvider), weather = ref.watch(weatherProvider).value;
    final saved = ref.watch(settingsProvider.select((s) => s.saved));
    final elsewhere = (snapshot?.active(DateTime.now()) ?? const <Alert>[]).where(
      (a) => !here.any((h) => h.id == a.id),
    );
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(weatherProvider);
          ref.invalidate(quakesProvider);
          await ref.read(alertsProvider.notifier).refresh();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text(tr('Alerts'), style: context.text.displaySmall),
            const SizedBox(height: 4),
            Text(
              snapshot?.checked == null
                  ? tr('Not checked yet. Pull down to try again when you have internet.')
                  : tr(snapshot!.failed ? 'Could not check now. Saved {0}.' : 'Official warnings, checked {0}', [
                      agoText(snapshot.checked!),
                    ]),
              style: context.text.bodyMedium?.copyWith(color: context.muted),
            ),
            const SizedBox(height: 18),
            if (here.isEmpty)
              _AllClear(known: snapshot?.checked != null && where.point != null, district: where.district)
            else
              for (final a in here) Padding(padding: const EdgeInsets.only(bottom: 10), child: AlertCard(a)),
            for (final p in saved)
              for (final a in ref.watch(alertsAtProvider(p.point)))
                if (!here.any((h) => h.id == a.id))
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: AlertCard(a, where: p.name),
                  ),
            if (elsewhere.isNotEmpty) ...[
              const SizedBox(height: 10),
              RowGroup(
                children: [
                  ListRow(
                    leading: const IconTile(Icons.public_rounded, tone: Tone.slate),
                    title: 'Other warnings in India',
                    detail: tr('{0} active now', [elsewhere.length]),
                    trailing: const Chevron(),
                    onTap: () => push<void>(context, const ElsewhereScreen()),
                  ),
                ],
              ),
            ],
            if (weather != null) ...[
              const SectionTitle('Next 24 hours'),
              _Now(weather),
              const SizedBox(height: 10),
              _Risks(risksToday(weather, DateTime.now())),
              const SectionTitle('7-day forecast'),
              _Week(weather.days),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${tr('Forecast')}: Open-Meteo, ${agoText(weather.checked)}. '
                  '${tr('Risk levels are an estimate by SafeEvac, not an official warning.')}',
                  style: context.text.bodySmall?.copyWith(color: context.muted),
                ),
              ),
            ],
            const SectionTitle('Earthquakes'),
            const _Quakes(),
          ],
        ),
      ),
    );
  }
}

class _AllClear extends StatelessWidget {
  const _AllClear({required this.known, required this.district});
  final bool known;
  final String? district;

  @override
  Widget build(BuildContext context) => HeroCard(
    colour: known ? const Color(0xFF0B7A3F) : const Color(0xFF475467),
    padding: const EdgeInsets.all(20),
    child: Row(
      children: [
        Icon(known ? Icons.gpp_good_rounded : Icons.cloud_off_rounded, size: 58),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                known
                    ? (district == null ? tr('No warnings here') : tr('No warnings in {0}', [tr(district!)]))
                    : tr('Warnings are not known yet'),
                style: context.text.headlineSmall?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                tr('If you see danger, act on it. Do not wait for a warning.'),
                style: context.text.bodyMedium?.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class AlertCard extends StatelessWidget {
  const AlertCard(this.alert, {super.key, this.where});
  final Alert alert;

  /// The saved place it covers, if it is not where the user is.
  final String? where;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(14),
    onTap: () => push<void>(context, AlertScreen(alert)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(alert.hazard?.icon ?? Icons.warning_rounded, solid: alert.level.solid, size: 50),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(alert.type), style: context.text.titleMedium),
              Text(
                where ?? alert.area,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyMedium?.copyWith(color: context.muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Pill(alert.level.label, tone: alert.level.tone),
                  Pill(tr('until {0}', [alertTime(alert.ends)]), tone: Tone.slate, icon: Icons.schedule_rounded),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The weather now, large enough to read at a glance.
class _Now extends StatelessWidget {
  const _Now(this.weather);
  final Weather weather;

  @override
  Widget build(BuildContext context) => HeroCard(
    padding: const EdgeInsets.fromLTRB(20, 14, 18, 14),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${weather.temperature.round()}°',
                style: context.text.displaySmall?.copyWith(color: Colors.white, fontSize: 46),
              ),
              Text(tr(sky(weather.code).$2), style: context.text.titleMedium?.copyWith(color: Colors.white)),
              Text(
                tr('Feels like {0}°', [weather.feels.round()]),
                style: context.text.bodyMedium?.copyWith(color: HeroCard.quiet),
              ),
            ],
          ),
        ),
        Icon(sky(weather.code).$1, color: skyColour(weather.code), size: 76),
      ],
    ),
  );
}

/// What the weather could do in the next 24 hours: one tile each, then advice for anything above low.
class _Risks extends StatelessWidget {
  const _Risks(this.risks);
  final List<Risk> risks;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TileGrid(
        children: [
          for (final r in risks)
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  IconTile(r.icon, tone: r.level.tone, size: 42),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(r.value, style: context.text.titleLarge?.copyWith(fontSize: 17)),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(
                              text: '${tr(r.name)} · ',
                              children: [
                                TextSpan(
                                  text: tr(r.level.label),
                                  style: TextStyle(color: r.level.tone.strong(context), fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            style: context.text.bodyMedium?.copyWith(color: context.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      for (final r in risks)
        if (r.level != RiskLevel.low)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Notice(icon: r.icon, tone: r.level.tone, title: r.name, text: r.advice),
          ),
    ],
  );
}

/// One row per day, with the temperature range drawn on a shared scale.
class _Week extends StatelessWidget {
  const _Week(this.days);
  final List<Day> days;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    final low = days.map((d) => d.low).reduce(min), high = days.map((d) => d.high).reduce(max);
    final range = max(1.0, high - low);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          for (final (i, d) in days.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  SizedBox(
                    width: 54,
                    child: Text(
                      i == 0 ? tr('Today') : tr(DateFormat('EEE').format(d.date)),
                      style: context.text.titleMedium,
                    ),
                  ),
                  Icon(sky(d.code).$1, color: skyColour(d.code), size: 24, semanticLabel: tr(sky(d.code).$2)),
                  SizedBox(
                    width: 62,
                    child: Text(
                      d.rain < 0.1 ? '' : '${d.rain.toStringAsFixed(d.rain < 10 ? 1 : 0)} mm',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: context.text.labelMedium?.copyWith(color: Tone.blue.strong(context)),
                    ),
                  ),
                  Text('${d.low.round()}°', style: context.text.bodyMedium?.copyWith(color: context.muted)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => Container(
                        height: 6,
                        alignment: Alignment.centerLeft,
                        decoration: BoxDecoration(color: context.colours.sunk, borderRadius: BorderRadius.circular(3)),
                        child: Container(
                          width: max(6, box.maxWidth * (d.high - d.low) / range),
                          margin: EdgeInsets.only(
                            left: max(0, min(box.maxWidth - 6, box.maxWidth * (d.low - low) / range)),
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            gradient: const LinearGradient(colors: [Color(0xFF4FA3F7), Color(0xFFF5A524)]),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${d.high.round()}°', style: context.text.titleMedium),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Quakes extends ConsumerWidget {
  const _Quakes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final point = ref.watch(locationProvider.select((l) => l.point));
    return switch (ref.watch(quakesProvider)) {
      AsyncData(:final value) when value.isNotEmpty => RowGroup(
        children: [
          for (final q in value)
            ListRow(
              leading: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Tone.amber.soft(context), borderRadius: BorderRadius.circular(15)),
                child: Text(
                  q.magnitude.toStringAsFixed(1),
                  textScaler: TextScaler.noScaling,
                  style: context.text.titleMedium?.copyWith(color: Tone.amber.strong(context)),
                ),
              ),
              title: q.place,
              detail:
                  '${agoText(q.time)}${point == null ? '' : ' · ${tr('{0} away', [distanceText(q.point.distanceTo(point))])}'}',
            ),
        ],
      ),
      AsyncData() => const Notice(
        icon: Icons.check_rounded,
        text: 'None above magnitude 3.5 within 800 km in the last 7 days. Source: US Geological Survey.',
      ),
      AsyncError() => const Notice(icon: Icons.cloud_off_rounded, text: 'Needs internet. Pull down to try again.'),
      _ => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class ElsewhereScreen extends ConsumerWidget {
  const ElsewhereScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final here = ref.watch(alertsHereProvider), point = ref.watch(locationProvider.select((l) => l.point));
    double away(Alert a) => point == null || a.centre == null ? 0 : a.centre!.distanceTo(point);
    final alerts = [
      for (final a in ref.watch(alertsProvider).value?.active(DateTime.now()) ?? const <Alert>[])
        if (!here.any((h) => h.id == a.id)) a,
    ]..sort((a, b) => away(a).compareTo(away(b)));
    return Scaffold(
      appBar: AppBar(title: Text(tr('Other warnings in India'))),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        itemCount: alerts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) => AlertCard(alerts[i]),
      ),
    );
  }
}

/// One official warning in full.
class AlertScreen extends ConsumerWidget {
  const AlertScreen(this.alert, {super.key});
  final Alert alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hazard = alert.hazard;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Official warning'))),
      bottomNavigationBar: hazard == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: () => showSafePlaces(context, ref, hazard),
                  icon: const Icon(Icons.directions_run_rounded),
                  label: Text(tr('Find a safe place')),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: alert.level.tone.soft(context), borderRadius: BorderRadius.circular(24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconTile(hazard?.icon ?? Icons.warning_rounded, solid: alert.level.solid, size: 60),
                const SizedBox(height: 16),
                Text(tr(alert.type), style: context.text.headlineMedium),
                const SizedBox(height: 2),
                Text(
                  tr(alert.level.label),
                  style: context.text.titleMedium?.copyWith(color: alert.level.tone.strong(context)),
                ),
              ],
            ),
          ),
          if (alert.message.isNotEmpty) ...[
            const SizedBox(height: 20),
            SelectableText(alert.message, style: context.text.bodyLarge),
          ],
          if (hazard != null) ...[
            const SectionTitle('What to do'),
            Text(tr(hazard.first), style: context.text.bodyLarge),
          ],
          const SectionTitle('Details'),
          RowGroup(
            children: [
              for (final (icon, label, value) in [
                (Icons.place_rounded, 'Area', alert.area),
                (Icons.schedule_rounded, 'From', alertTime(alert.starts)),
                (Icons.event_busy_rounded, 'Until', alertTime(alert.ends)),
                (Icons.account_balance_rounded, 'Issued by', alert.source),
              ])
                if (value.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 21, color: context.muted),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 80,
                          child: Text(tr(label), style: context.text.bodyMedium?.copyWith(color: context.muted)),
                        ),
                        Expanded(child: Text(value, style: context.text.bodyMedium)),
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
