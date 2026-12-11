import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:material_ui/material_ui.dart';

/// How much sharper than the screen grid the pictures are drawn.
const mapIconScale = 3.0;

/// The colour of each kind of place, the same on the map and in lists. Green marks places to shelter in.
extension PlaceColours on PlaceKind {
  Tone get tone => switch (this) {
    PlaceKind.shelter || PlaceKind.school || PlaceKind.college || PlaceKind.hall || PlaceKind.open => Tone.green,
    PlaceKind.hospital => Tone.rose,
    PlaceKind.police => Tone.blue,
    PlaceKind.fire => Tone.orange,
  };

  Color get solid => switch (this) {
    PlaceKind.shelter || PlaceKind.school || PlaceKind.college || PlaceKind.hall => Solid.safe,
    PlaceKind.open => const Color(0xFF5B9A2E),
    PlaceKind.hospital => const Color(0xFFDB3A74),
    PlaceKind.police => const Color(0xFF3D5AD9),
    PlaceKind.fire => const Color(0xFFEE6C1A),
  };
}

/// Every picture the map needs, as PNG files.
Future<Map<String, Uint8List>> drawMapIcons() async => {
  for (final kind in PlaceKind.values) kind.name: await _dot(kind.icon, kind.solid, 32),
  for (final kind in SavedKind.values) 'saved-${kind.name}': await _dot(kind.icon, const Color(0xFF111827), 34),
  'me': await _dot(Icons.navigation_rounded, const Color(0xFF2563EB), 38),
  'sos': await _dot(Icons.sos_rounded, Solid.sos, 42),
  'goal': await _pin(Icons.flag_rounded, Solid.safe, 46),
};

/// A round marker with a white edge and a soft shadow.
Future<Uint8List> _dot(IconData icon, Color colour, double size) => _draw(Size.square(size), (canvas) {
  final centre = Offset(size / 2, size / 2), radius = size / 2 - 2;
  canvas
    ..drawCircle(centre + const Offset(0, 1), radius, _shadow)
    ..drawCircle(centre, radius, Paint()..color = Colors.white)
    ..drawCircle(centre, radius - 2, Paint()..color = colour);
  _letter(canvas, icon, centre, size * 0.5);
});

/// A map pin that points at the place being travelled to.
Future<Uint8List> _pin(IconData icon, Color colour, double size) => _draw(Size(size, size * 1.24), (canvas) {
  final centre = Offset(size / 2, size / 2), radius = size / 2 - 2;
  Path shape(double r) {
    final tip = Offset(centre.dx, centre.dy + radius + size * 0.2 - (radius - r));
    return Path()
      ..addOval(Rect.fromCircle(center: centre, radius: r))
      ..addPolygon([centre + Offset(-r * 0.62, r * 0.74), tip, centre + Offset(r * 0.62, r * 0.74)], true);
  }

  canvas
    ..drawPath(shape(radius).shift(const Offset(0, 1)), _shadow)
    ..drawPath(shape(radius), Paint()..color = Colors.white)
    ..drawPath(shape(radius - 2.5), Paint()..color = colour);
  _letter(canvas, icon, centre, size * 0.5);
});

final _shadow = Paint()
  ..color = const Color(0x55000000)
  ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6);

void _letter(Canvas canvas, IconData icon, Offset centre, double size) {
  final letter = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: Colors.white),
    ),
  )..layout();
  letter.paint(canvas, centre - Offset(letter.width / 2, letter.height / 2));
}

Future<Uint8List> _draw(Size size, void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder)..scale(mapIconScale));
  final image = await recorder.endRecording().toImage(
    (size.width * mapIconScale).round(),
    (size.height * mapIconScale).round(),
  );
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}
