import 'package:disaster_evacuation_app/features/places/shelter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class MapViewScreen extends StatefulWidget {
  final Shelter shelter;
  final Position currentPosition;

  const MapViewScreen({super.key, required this.shelter, required this.currentPosition});

  @override
  _MapViewScreenState createState() => _MapViewScreenState();
}

class _MapViewScreenState extends State<MapViewScreen> {
  final MapController _mapController = MapController();
  bool _showRoute = true;

  void _zoomIn() {
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, currentZoom + 1);
  }

  void _zoomOut() {
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, currentZoom - 1);
  }

  void _centerOnMe() {
    final myLocation = LatLng(widget.currentPosition.latitude, widget.currentPosition.longitude);
    _mapController.move(myLocation, 15.0);
  }

  void _centerOnShelter() {
    final shelterLocation = LatLng(widget.shelter.latitude, widget.shelter.longitude);
    _mapController.move(shelterLocation, 15.0);
  }

  @override
  Widget build(BuildContext context) {
    final startPoint = LatLng(widget.currentPosition.latitude, widget.currentPosition.longitude);
    final endPoint = LatLng(widget.shelter.latitude, widget.shelter.longitude);

    return Scaffold(
      appBar: AppBar(
        title: Text('Navigate to Shelter'),
        actions: [
          IconButton(
            onPressed: () {
              setState(() => _showRoute = !_showRoute);
            },
            icon: Icon(_showRoute ? Icons.route : Icons.route_outlined),
            tooltip: 'Toggle Route',
          ),
          IconButton(
            onPressed: _centerOnMe,
            icon: Icon(Icons.my_location),
            tooltip: 'Center on Me',
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: startPoint,
              initialZoom: 13.0,
              minZoom: 5.0,
              maxZoom: 18.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'io.github.asif1011a.safeevac',
              ),
              
              if (_showRoute)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: [startPoint, endPoint],
                      color: Colors.blue,
                      strokeWidth: 4.0,
                    ),
                  ],
                ),
              
              MarkerLayer(
                markers: [
                  Marker(
                    point: startPoint,
                    width: 80,
                    height: 80,
                    child: Column(
                      children: [
                        Icon(Icons.person_pin_circle, color: Colors.blue, size: 40),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.blue, width: 2),
                          ),
                          child: Text('You', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 10)),
                        ),
                      ],
                    ),
                  ),
                  Marker(
                    point: endPoint,
                    width: 80,
                    height: 80,
                    child: GestureDetector(
                      onTap: _centerOnShelter,
                      child: Column(
                        children: [
                          Icon(Icons.home, color: Colors.green, size: 40),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.green, width: 2),
                            ),
                            child: Text('Shelter', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 10)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              
              RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('OpenStreetMap'),
                ],
              ),
            ],
          ),
          
          // Zoom Controls
          Positioned(
            right: 16,
            top: 100,
            child: Column(
              children: [
                FloatingActionButton(
                  heroTag: 'zoom_in',
                  mini: true,
                  onPressed: _zoomIn,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  child: Icon(Icons.add),
                ),
                SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'zoom_out',
                  mini: true,
                  onPressed: _zoomOut,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  child: Icon(Icons.remove),
                ),
                SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'center_me',
                  mini: true,
                  onPressed: _centerOnMe,
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  child: Icon(Icons.gps_fixed),
                ),
              ],
            ),
          ),
          
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Card(
              elevation: 8,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.shelter.name,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.straighten, size: 16, color: Colors.blue),
                            SizedBox(width: 4),
                            Text(
                              '${widget.shelter.distanceFrom(widget.currentPosition.latitude, widget.currentPosition.longitude).toStringAsFixed(2)} km',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Icon(Icons.access_time, size: 16, color: Colors.orange),
                            SizedBox(width: 4),
                            Text(
                              '${((widget.shelter.distanceFrom(widget.currentPosition.latitude, widget.currentPosition.longitude) / 5) * 60).toStringAsFixed(0)} min',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          builder: (context) => Container(
                            padding: EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.shelter.name,
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                ),
                                SizedBox(height: 12),
                                Text('Contact: ${widget.shelter.contact}'),
                                SizedBox(height: 8),
                                Text('Capacity: ${widget.shelter.currentOccupancy}/${widget.shelter.capacity}'),
                                SizedBox(height: 12),
                                Text('Facilities:', style: TextStyle(fontWeight: FontWeight.bold)),
                                SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: widget.shelter.facilities.map((f) => Chip(label: Text(f, style: TextStyle(fontSize: 12)))).toList(),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      icon: Icon(Icons.info),
                      label: Text('SHELTER INFO'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: Size(double.infinity, 45),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
