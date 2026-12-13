import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_screen.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/guides/guides_screen.dart';
import 'package:disaster_evacuation_app/features/home/home_screen.dart';
import 'package:disaster_evacuation_app/features/home/welcome_screen.dart';
import 'package:disaster_evacuation_app/features/journey/journey.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/map/map_files.dart';
import 'package:disaster_evacuation_app/features/me/me_screen.dart';
import 'package:disaster_evacuation_app/features/practice/practice.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:disaster_evacuation_app/features/sos/sos_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class SafeEvacApp extends ConsumerWidget {
  const SafeEvacApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (welcomed, language) = ref.watch(settingsProvider.select((s) => (s.welcomed, s.language)));
    Language.current = language;
    return MaterialApp(
      // A new language draws every screen again.
      key: ValueKey(language),
      title: 'SafeEvac',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      builder: (context, child) => _Frame(child: child!),
      home: welcomed ? const Shell() : const WelcomeScreen(),
    );
  }
}

/// Sets the colour of the phone's own icons, and puts a PRACTICE strip above every screen during a drill,
/// so a drill can never look real.
class _Frame extends ConsumerWidget {
  const _Frame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final practice = ref.watch(practiceProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: dark || practice != null ? Brightness.light : Brightness.dark,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
      child: Column(
        children: [
          if (practice != null)
            Material(
              color: const Color(0xFF5B3CC4),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.only(left: 18, right: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.sports_score_rounded, color: Colors.white, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${tr('PRACTICE')}: ${tr(practice.hazard.label)}',
                          style: context.text.titleMedium?.copyWith(color: Colors.white),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: Colors.white),
                        onPressed: () {
                          ref.read(journeyProvider.notifier).stop();
                          ref.read(choiceProvider.notifier).close();
                          ref.read(practiceProvider.notifier).stop();
                        },
                        child: Text(tr('End drill')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: practice == null ? child : MediaQuery.removePadding(context: context, removeTop: true, child: child),
          ),
        ],
      ),
    );
  }
}

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  final _opened = {AppTab.map};
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Warnings may have changed while the app was in the background.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(alertsProvider.notifier).refresh();
        ref.read(locationProvider.notifier).locate();
      },
      onHide: () {
        if (ref.read(journeyProvider) == null) ref.read(locationProvider.notifier).pause();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(locationProvider.notifier).locate();
      ref.read(mapFilesProvider); // Copy the maps early, so they are ready when needed.
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(tabProvider);
    // Choosing a place and following directions use the whole screen.
    final full =
        tab == AppTab.map &&
        (ref.watch(journeyProvider.select((j) => j != null)) || ref.watch(choiceProvider.select((c) => c != null)));
    _opened.add(tab);
    return PopScope(
      canPop: tab == AppTab.map,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && tab != AppTab.map) ref.read(tabProvider.notifier).open(AppTab.map);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: tab != AppTab.map,
        body: IndexedStack(
          index: tab.index,
          children: [
            for (final (i, screen) in const [
              HomeScreen(),
              AlertsScreen(),
              SosScreen(),
              GuidesScreen(),
              MeScreen(),
            ].indexed)
              _opened.contains(AppTab.values[i]) ? screen : const SizedBox(),
          ],
        ),
        bottomNavigationBar: full ? null : const _BottomBar(),
      ),
    );
  }
}

class _BottomBar extends ConsumerWidget {
  const _BottomBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(tabProvider), c = context.colours;
    final alerts = ref.watch(alertsHereProvider.select((a) => a.length)), sosOn = ref.watch(sosOnProvider);
    final open = ref.read(tabProvider.notifier).open;
    Widget item(AppTab t, IconData icon, String label, {int badge = 0}) {
      final selected = t == tab, colour = selected ? Tone.blue.strong(context) : c.muted;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: InkResponse(
            onTap: () => open(t),
            radius: 40,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Badge.count(
                  count: badge,
                  isLabelVisible: badge > 0,
                  backgroundColor: Solid.sos,
                  textColor: Colors.white,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 54,
                    height: 30,
                    decoration: BoxDecoration(
                      color: selected ? Tone.blue.soft(context) : Colors.transparent,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(icon, size: 24, color: colour),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr(label),
                  maxLines: 1,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                  style: TextStyle(
                    fontSize: 12,
                    color: colour,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: c.surface,
      child: SafeArea(
        top: false,
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              item(AppTab.map, Icons.map_rounded, 'Map'),
              item(AppTab.alerts, Icons.notifications_rounded, 'Alerts', badge: alerts),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: tab == AppTab.sos,
                  label: 'SOS',
                  excludeSemantics: true,
                  child: Center(
                    child: Material(
                      color: Solid.sos,
                      shape: CircleBorder(
                        side: BorderSide(
                          color: sosOn || tab == AppTab.sos ? Solid.sos.withValues(alpha: 0.28) : Colors.transparent,
                          width: 4,
                          strokeAlign: BorderSide.strokeAlignOutside,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => open(AppTab.sos),
                        child: const SizedBox.square(
                          dimension: 52,
                          child: Center(
                            child: Text(
                              'SOS',
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              item(AppTab.learn, Icons.menu_book_rounded, 'Learn'),
              item(AppTab.me, Icons.person_rounded, 'Me'),
            ],
          ),
        ),
      ),
    );
  }
}
