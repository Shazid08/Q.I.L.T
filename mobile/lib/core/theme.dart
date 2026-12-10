import 'package:flutter/material.dart';

class QiltTheme {
  QiltTheme._();

  static const Color navyInk = Color(0xFF0F172A);
  static const Color cobaltPrimary = Color(0xFF2563EB);
  static const Color indigoSecondary = Color(0xFF4F46E5);
  static const Color accentGreen = Color(0xFF0F766E);
  static const Color dangerRed = Color(0xFFDC2626);
  static const Color warningAmber = Color(0xFFD97706);

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: cobaltPrimary,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFDBEAFE),
      onPrimaryContainer: Color(0xFF1E3A8A),
      secondary: indigoSecondary,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE0E7FF),
      onSecondaryContainer: Color(0xFF312E81),
      tertiary: accentGreen,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFCCFBF1),
      onTertiaryContainer: Color(0xFF115E59),
      error: dangerRed,
      onError: Colors.white,
      errorContainer: Color(0xFFFEE2E2),
      onErrorContainer: Color(0xFF991B1B),
      surface: Color(0xFFFFFFFF),
      onSurface: navyInk,
      surfaceContainerHighest: Color(0xFFE2E8F0),
      surfaceContainerHigh: Color(0xFFF1F5F9),
      surfaceContainer: Color(0xFFF8FAFC),
      onSurfaceVariant: Color(0xFF475569),
      outline: Color(0xFFCBD5E1),
      outlineVariant: Color(0xFFE2E8F0),
    );
    return _buildTheme(
      scheme: scheme,
      scaffoldBg: const Color(0xFFF1F5F9),
      barBg: Colors.white,
      cardBorder: const Color(0xFFE2E8F0),
      inputBorder: const Color(0xFFCBD5E1),
      inputFill: Colors.white,
      tabInactive: const Color(0xFF64748B),
      selectedChipText: const Color(0xFF1E3A8A),
    );
  }

  static ThemeData dark() {
    const skyPrimary = Color(0xFF3B82F6);
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: skyPrimary,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF1E3A8A),
      onPrimaryContainer: Color(0xFFDBEAFE),
      secondary: Color(0xFF818CF8),
      onSecondary: Color(0xFF0F172A),
      secondaryContainer: Color(0xFF312E81),
      onSecondaryContainer: Color(0xFFE0E7FF),
      tertiary: Color(0xFF2DD4BF),
      onTertiary: Color(0xFF042F2E),
      tertiaryContainer: Color(0xFF115E59),
      onTertiaryContainer: Color(0xFFCCFBF1),
      error: Color(0xFFF87171),
      onError: Color(0xFF450A0A),
      errorContainer: Color(0xFF7F1D1D),
      onErrorContainer: Color(0xFFFEE2E2),
      surface: Color(0xFF131C31),
      onSurface: Color(0xFFF8FAFC),
      surfaceContainerHighest: Color(0xFF1E293B),
      surfaceContainerHigh: Color(0xFF182238),
      surfaceContainer: Color(0xFF0F172A),
      onSurfaceVariant: Color(0xFF94A3B8),
      outline: Color(0xFF334155),
      outlineVariant: Color(0xFF1E293B),
    );
    return _buildTheme(
      scheme: scheme,
      scaffoldBg: const Color(0xFF0B1120),
      barBg: const Color(0xFF0F172A),
      cardBorder: const Color(0xFF1E293B),
      inputBorder: const Color(0xFF334155),
      inputFill: const Color(0xFF0F172A),
      tabInactive: const Color(0xFF94A3B8),
      selectedChipText: const Color(0xFFDBEAFE),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required Color scaffoldBg,
    required Color barBg,
    required Color cardBorder,
    required Color inputBorder,
    required Color inputFill,
    required Color tabInactive,
    required Color selectedChipText,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: cardBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: barBg,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        shape: Border(bottom: BorderSide(color: cardBorder)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: tabInactive,
        indicatorColor: scheme.primary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: barBg,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : tabInactive,
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: inputBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return scheme.primaryContainer;
            }
            return scheme.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return selectedChipText;
            }
            return scheme.onSurfaceVariant;
          }),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: inputBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
    );
  }
}
