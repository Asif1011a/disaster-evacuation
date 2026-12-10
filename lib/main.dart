import 'package:disaster_evacuation_app/app/app.dart';
import 'package:disaster_evacuation_app/app/app_state.dart';
import 'package:disaster_evacuation_app/core/database/app_database.dart';
import 'package:disaster_evacuation_app/core/location/location_service.dart';
import 'package:disaster_evacuation_app/core/network/network_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDatabase.instance.database;
  
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => LocationService()),
        ChangeNotifierProvider(create: (_) => NetworkService()),
      ],
      child: DisasterEvacuationApp(),
    ),
  );
}
