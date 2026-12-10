import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

class BluetoothAlertScreen extends StatefulWidget {
  final Position currentPosition;
  final String message;

  const BluetoothAlertScreen({super.key, required this.currentPosition, required this.message});

  @override
  _BluetoothAlertScreenState createState() => _BluetoothAlertScreenState();
}

class _BluetoothAlertScreenState extends State<BluetoothAlertScreen> {
  bool _isBroadcasting = false;
  List<String> _devices = [];

  @override
  void initState() {
    super.initState();
    _startBroadcast();
  }

  Future<void> _startBroadcast() async {
    setState(() => _isBroadcasting = true);
    await Future.delayed(Duration(seconds: 2));
    setState(() {
      _isBroadcasting = false;
      _devices = ['Device 1 - 50m', 'Device 2 - 120m', 'Device 3 - 200m'];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Share via Bluetooth')),
      body: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.bluetooth, size: 64, color: Colors.blue),
                    SizedBox(height: 16),
                    Text('Broadcasting Alert', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text(widget.message, textAlign: TextAlign.center),
                    SizedBox(height: 16),
                    _isBroadcasting
                        ? CircularProgressIndicator()
                        : Icon(Icons.check_circle, color: Colors.green, size: 48),
                  ],
                ),
              ),
            ),
            SizedBox(height: 20),
            Text('Nearby Devices', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            Expanded(
              child: _devices.isEmpty
                  ? Center(child: Text('No devices found'))
                  : ListView.builder(
                      itemCount: _devices.length,
                      itemBuilder: (context, index) {
                        return Card(
                          child: ListTile(
                            leading: Icon(Icons.phone_android, color: Colors.blue),
                            title: Text(_devices[index]),
                            trailing: Icon(Icons.check, color: Colors.green),
                          ),
                        );
                      },
                    ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(minimumSize: Size(double.infinity, 50)),
              child: Text('DONE'),
            ),
          ],
        ),
      ),
    );
  }
}
