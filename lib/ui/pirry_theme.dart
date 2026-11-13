import 'package:flutter/material.dart';

const pirryRed = Color(0xFFD91E18);
const pirryYellow = Color(0xFFFFC20E);
const pirryBlack = Color(0xFF0A0A0A);

ThemeData pirryTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: pirryYellow,
        brightness: Brightness.light,
      ).copyWith(
        primary: pirryRed,
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFFFE9AA),
        onPrimaryContainer: pirryBlack,
        surfaceTint: Colors.transparent,
        errorContainer: const Color(0xFFFFE8D3),
        onErrorContainer: const Color(0xFF711415),
        secondaryContainer: pirryYellow,
        onSecondaryContainer: pirryBlack,
        surface: Colors.white,
        surfaceContainerLow: const Color(0xFFFFFBF5),
        surfaceContainerHigh: const Color(0xFFFFF5DD),
        onSurface: pirryBlack,
        onSurfaceVariant: const Color(0xFF60564E),
        outline: const Color(0xFF81736A),
        outlineVariant: const Color(0xFFE9E1D9),
      );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final corners = BorderRadius.circular(16);
  return base.copyWith(
    scaffoldBackgroundColor: Colors.white,
    textTheme: base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
      ),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -0.7,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(borderRadius: corners),
      enabledBorder: OutlineInputBorder(
        borderRadius: corners,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 5,
      shadowColor: const Color(0x5539271D),
      shape: RoundedRectangleBorder(
        borderRadius: corners,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    listTileTheme: ListTileThemeData(
      tileColor: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: corners),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: pirryYellow,
      foregroundColor: pirryBlack,
      elevation: 2,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class PirryBrand extends StatelessWidget {
  const PirryBrand({super.key, this.inAppBar = false});

  final bool inAppBar;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: pirryYellow,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Padding(
            padding: EdgeInsets.all(10),
            child: Icon(Icons.lunch_dining_rounded, color: pirryBlack),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            'Pirry Ledger',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: inAppBar ? pirryYellow : pirryRed,
              fontWeight: FontWeight.w900,
              fontSize: 22,
            ),
          ),
        ),
      ],
    );
  }
}
