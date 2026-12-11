import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/features/guides/guides_data.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The things worth doing before a disaster, and which ones are done.
class Readiness {
  const Readiness({
    required this.location,
    required this.family,
    required this.notify,
    required this.medical,
    required this.places,
    required this.bag,
  });
  final bool location, family, notify, medical, places, bag;

  List<bool> get _all => [location, family, notify, medical, places, bag];
  int get done => _all.where((d) => d).length;
  int get total => _all.length;
}

final readinessProvider = Provider<Readiness>((ref) {
  final s = ref.watch(settingsProvider);
  return Readiness(
    location: ref.watch(locationProvider.select((l) => l.exact)),
    family: s.contacts.isNotEmpty,
    notify: s.notify,
    medical: s.medical.isNotEmpty,
    places: s.saved.isNotEmpty,
    bag: s.packed.length >= kitItems.length,
  );
});

class ReadyRing extends StatelessWidget {
  const ReadyRing(this.ready, {super.key, required this.size, this.onNavy = false});
  final Readiness ready;
  final bool onNavy;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox.expand(
          child: TweenAnimationBuilder(
            tween: Tween<double>(begin: 0, end: ready.done / ready.total),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => CircularProgressIndicator(
              value: value,
              strokeWidth: size * 0.11,
              strokeCap: StrokeCap.round,
              color: onNavy ? const Color(0xFF3DDC97) : Solid.safe,
              backgroundColor: onNavy ? Colors.white24 : context.colours.line,
            ),
          ),
        ),
        Text(
          '${ready.done}/${ready.total}',
          textScaler: TextScaler.noScaling,
          style: context.text.titleMedium?.copyWith(fontSize: size * 0.27, color: onNavy ? Colors.white : null),
        ),
      ],
    ),
  );
}
