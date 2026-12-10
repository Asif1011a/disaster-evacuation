// Phase 0 experiment: can the app draw a detailed map from a file on the phone, with no internet?
//
// 1. Make the map file with tool/data/extract_map.py
// 2. Copy it to Android/data/io.github.asif1011a.safeevac/files/chennai.pmtiles on the phone
// 3. Turn on airplane mode, then: flutter run -t lib/experiments/offline_map_experiment.dart
import 'dart:convert';
import 'dart:io';

import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

void main() => runApp(const MaterialApp(home: OfflineMapExperiment()));

Map<String, Object> _fill(String id, String color) => {
      'id': id,
      'type': 'fill',
      'source': 'district',
      'source-layer': id,
      'paint': {'fill-color': color},
    };

String _style(String file) => jsonEncode({
      'version': 8,
      'sources': {
        'district': {'type': 'vector', 'url': 'pmtiles://file://$file'},
      },
      'layers': [
        {
          'id': 'background',
          'type': 'background',
          'paint': {'background-color': '#9cc9e3'},
        },
        _fill('earth', '#f4f1ea'),
        _fill('landuse', '#dfe8d0'),
        _fill('water', '#9cc9e3'),
        {
          ..._fill('buildings', '#d9d0c4'),
          'minzoom': 13,
        },
        {
          'id': 'roads',
          'type': 'line',
          'source': 'district',
          'source-layer': 'roads',
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': '#c0392b',
            'line-width': ['interpolate', ['linear'], ['zoom'], 9, 0.4, 16, 5],
          },
        },
      ],
    });

class OfflineMapExperiment extends StatefulWidget {
  const OfflineMapExperiment({super.key});

  @override
  State<OfflineMapExperiment> createState() => _OfflineMapExperimentState();
}

class _OfflineMapExperimentState extends State<OfflineMapExperiment> {
  late final Future<File?> _file = _findMap();
  final _clock = Stopwatch()..start();
  String _result = 'Drawing...';

  Future<File?> _findMap() async {
    final folder = await getExternalStorageDirectory();
    final file = File('${folder!.path}/chennai.pmtiles');
    return await file.exists() ? file : null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Offline map: $_result')),
      body: FutureBuilder(
        future: _file,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final file = snapshot.data;
          if (file == null) {
            return Center(child: Text('Map file not found: ${snapshot.error ?? 'copy it to the phone first'}'));
          }
          return MapLibreMap(
            styleString: _style(file.path),
            initialCameraPosition: const CameraPosition(target: LatLng(13.0475, 80.2624), zoom: 13),
            onStyleLoadedCallback: () =>
                setState(() => _result = 'ready in ${_clock.elapsedMilliseconds} ms'),
          );
        },
      ),
    );
  }
}
