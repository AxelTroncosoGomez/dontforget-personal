import 'package:flutter/material.dart';

/// Colors with a meaning that Material's scheme does not cover.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({required this.pending});

  final Color pending;

  static StatusColors of(BuildContext context) =>
      Theme.of(context).extension<StatusColors>()!;

  @override
  StatusColors copyWith({Color? pending}) =>
      StatusColors(pending: pending ?? this.pending);

  @override
  StatusColors lerp(StatusColors? other, double t) =>
      StatusColors(pending: Color.lerp(pending, other?.pending, t)!);
}

abstract final class AppTheme {
  static const pagePadding = 20.0;

  static final light = _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF0B5D5E),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFD3E6E5),
      onPrimaryContainer: Color(0xFF063C3D),
      secondary: Color(0xFF0B5D5E),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFDCE8E7),
      onSecondaryContainer: Color(0xFF063C3D),
      error: Color(0xFFB3261E),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFF8DEDB),
      onErrorContainer: Color(0xFF7A1710),
      surface: Color(0xFFF4F6F6),
      onSurface: Color(0xFF16211F),
      onSurfaceVariant: Color(0xFF56625F),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFFFFFFF),
      surfaceContainer: Color(0xFFFFFFFF),
      surfaceContainerHigh: Color(0xFFFFFFFF),
      surfaceContainerHighest: Color(0xFFE7ECEB),
      outline: Color(0xFF75817E),
      outlineVariant: Color(0xFFD5DCDB),
      inverseSurface: Color(0xFF1F2A28),
      onInverseSurface: Color(0xFFF0F4F3),
      inversePrimary: Color(0xFF6CC5C1),
    ),
    const StatusColors(pending: Color(0xFF8A5A00)),
  );

  static final dark = _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF6CC5C1),
      onPrimary: Color(0xFF06302F),
      primaryContainer: Color(0xFF17494A),
      onPrimaryContainer: Color(0xFFCDEBE9),
      secondary: Color(0xFF6CC5C1),
      onSecondary: Color(0xFF06302F),
      secondaryContainer: Color(0xFF1F3B3B),
      onSecondaryContainer: Color(0xFFCDEBE9),
      error: Color(0xFFFF8A7A),
      onError: Color(0xFF4A0D07),
      errorContainer: Color(0xFF5A1F19),
      onErrorContainer: Color(0xFFFFDAD4),
      surface: Color(0xFF111516),
      onSurface: Color(0xFFE6EBEA),
      onSurfaceVariant: Color(0xFFA3AFAD),
      surfaceContainerLowest: Color(0xFF0C0F10),
      surfaceContainerLow: Color(0xFF181D1E),
      surfaceContainer: Color(0xFF1B2122),
      surfaceContainerHigh: Color(0xFF1F2627),
      surfaceContainerHighest: Color(0xFF2A3233),
      outline: Color(0xFF82908D),
      outlineVariant: Color(0xFF323B3C),
      inverseSurface: Color(0xFFE6EBEA),
      onInverseSurface: Color(0xFF1B2122),
      inversePrimary: Color(0xFF0B5D5E),
    ),
    const StatusColors(pending: Color(0xFFE9B44C)),
  );

  static ThemeData _build(ColorScheme scheme, StatusColors status) {
    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: 'IBMPlexSans',
      extensions: [status],
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    const buttonSize = Size(64, 48);
    final text = base.textTheme;
    TextStyle? strong(TextStyle? style) =>
        style?.copyWith(fontWeight: FontWeight.w600);
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text.copyWith(
        displayMedium: strong(text.displayMedium)?.copyWith(letterSpacing: -1),
        displaySmall: strong(text.displaySmall)?.copyWith(letterSpacing: -0.5),
        headlineSmall: strong(text.headlineSmall),
        titleLarge: strong(text.titleLarge),
        titleMedium: strong(text.titleMedium)?.copyWith(letterSpacing: 0),
        titleSmall: strong(text.titleSmall),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 4,
        titleTextStyle: strong(
          text.titleLarge,
        )?.copyWith(color: scheme.onSurface),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: scheme.surface,
        shape: const RoundedRectangleBorder(),
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
        backgroundColor: scheme.surface,
        elevation: 0,
        tileHeight: 52,
        indicatorShape: shape,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        space: 1,
        thickness: 1,
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: pagePadding),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: buttonSize, shape: shape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: shape,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: shape),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: shape,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
    );
  }
}

/// Same-width digits, for amounts in lists and running clocks.
const tabularFigures = [FontFeature.tabularFigures()];
