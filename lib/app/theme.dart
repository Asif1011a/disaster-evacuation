import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const primaryRed = Color(0xFFD32F2F);
  static const darkRed = Color(0xFF9A0007);
  
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      primaryColor: primaryRed,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryRed,
        brightness: Brightness.light,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: primaryRed,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
    );
  }
}
