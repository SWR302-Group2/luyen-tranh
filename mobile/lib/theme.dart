import 'package:material_ui/material_ui.dart';

import 'widgets.dart';

ThemeData appTheme(ThemeData base) {
  final colors = base.colorScheme;
  final small = RoundedRectangleBorder(borderRadius: BorderRadius.circular(3));
  final large = RoundedRectangleBorder(borderRadius: BorderRadius.circular(4));
  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(3),
        borderSide: BorderSide(color: color, width: width),
      );
  final button = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(64, 44)),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
    shape: WidgetStatePropertyAll(small),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    // Nội dung nút lún nhẹ khi bấm.
    foregroundBuilder: (context, states, child) => AnimatedScale(
      scale: states.contains(WidgetState.pressed) ? 0.95 : 1,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 100),
      child: child,
    ),
  );

  return base.copyWith(
    appBarTheme: const AppBarThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: line)),
      titleTextStyle: TextStyle(
        color: jadeDeep,
        fontFamily: 'Playfair Display',
        fontSize: 21,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: large.copyWith(side: const BorderSide(color: line)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.copyWith(
        backgroundColor: const WidgetStatePropertyAll(surface),
        side: const WidgetStatePropertyAll(BorderSide(color: line)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: button),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(small),
        side: const WidgetStatePropertyAll(BorderSide(color: line)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? jadeDeep : paper,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? paper : muted,
        ),
        textStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 13,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: field(line),
      enabledBorder: field(line),
      disabledBorder: field(line),
      focusedBorder: field(jade, 2),
      errorBorder: field(colors.error),
      focusedErrorBorder: field(colors.error, 2),
    ),
    scrollbarTheme: const ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(jade),
      thickness: WidgetStatePropertyAll(5),
      radius: Radius.circular(4),
      crossAxisMargin: 2,
      mainAxisMargin: 3,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: mint,
      indicatorShape: small,
    ),
    dialogTheme: DialogThemeData(backgroundColor: surface, shape: large),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: jadeDeep,
      shape: small,
    ),
    dividerTheme: const DividerThemeData(color: line),
  );
}
