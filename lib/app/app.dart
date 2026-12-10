import 'package:disaster_evacuation_app/app/constants.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/features/home/splash_screen.dart';
import 'package:material_ui/material_ui.dart';

class DisasterEvacuationApp extends StatelessWidget {
  const DisasterEvacuationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: SplashScreen(),
    );
  }
}
