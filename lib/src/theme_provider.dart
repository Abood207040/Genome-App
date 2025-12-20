import 'package:flutter/material.dart';

class ThemeProvider extends ChangeNotifier {
  // حالة الوضع الداكن
  bool isDarkMode = false;

  // لإرجاع ThemeMode الحالي (Light / Dark)
  ThemeMode get currentTheme => isDarkMode ? ThemeMode.dark : ThemeMode.light;

  // تبديل الوضع الداكن
  void toggleTheme([bool? value]) {
    if (value != null) {
      isDarkMode = value;
    } else {
      isDarkMode = !isDarkMode;
    }
    notifyListeners();
  }

  // ThemeData للوضع الفاتح
  ThemeData get lightTheme => ThemeData(
        brightness: Brightness.light,
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF1E2046),
          secondary: Color(0xFFE84118),
          background: Colors.white,
        ),
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'Poppins',
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Colors.black87),
          bodyMedium: TextStyle(color: Colors.black87),
        ),
        cardColor: Colors.white,
        switchTheme: SwitchThemeData(
          thumbColor: MaterialStateProperty.all(Color(0xFF4A64FE)),
          trackColor: MaterialStateProperty.all(Color(0xFFBDBDBD)),
        ),
      );

  // ThemeData للوضع الداكن
  ThemeData get darkTheme => ThemeData(
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF6366F1), // Modern indigo
          secondary: Color(0xFFF59E0B), // Warm amber
          background: Color(0xFF0F0F23), // Deep dark blue-gray
          surface: Color(0xFF1A1A35), // Slightly lighter surface
          onBackground: Color(0xFFE2E8F0), // Light gray text
          onSurface: Color(0xFFE2E8F0), // Light gray text
        ),
        scaffoldBackgroundColor: const Color(0xFF0F0F23),
        cardColor: const Color(0xFF1A1A35),
        fontFamily: 'Poppins',
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFFE2E8F0)),
          bodyMedium: TextStyle(color: Color(0xFFCBD5E1)),
          titleLarge: TextStyle(color: Color(0xFFF8FAFC)),
          headlineSmall: TextStyle(color: Color(0xFFF8FAFC)),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1A1A35),
          foregroundColor: Color(0xFFE2E8F0),
          elevation: 0,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6366F1),
            foregroundColor: Colors.white,
            elevation: 2,
            shadowColor: const Color(0xFF6366F1).withOpacity(0.3),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF242449),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF3B3B5A)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF3B3B5A)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
          ),
          labelStyle: const TextStyle(color: Color(0xFFCBD5E1)),
          hintStyle: const TextStyle(color: Color(0xFF64748B)),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.selected)) {
              return const Color(0xFFF59E0B); // Amber when on
            }
            return const Color(0xFF64748B); // Gray when off
          }),
          trackColor: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.selected)) {
              return const Color(0xFFF59E0B).withOpacity(0.3);
            }
            return const Color(0xFF374151);
          }),
        ),
        dividerColor: const Color(0xFF3B3B5A),
        iconTheme: const IconThemeData(color: Color(0xFFE2E8F0)),
      );
}
