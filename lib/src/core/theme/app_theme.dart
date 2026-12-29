import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../widgets/press.dart';
import 'page_transitions.dart';
import 'tokens.dart';

/// Inter for Latin, Cyrillic and digits, FiraGO for Georgian: bundled, so both
/// platforms look the same and nothing is fetched. Not google_fonts, whose
/// generated table chokes the IDE's analysis server and which downloads the
/// face on first launch.
const kFontFamily = 'Inter';
const kFontFallback = ['FiraGO'];

/// A component's own style. The theme's font only reaches the text theme, so
/// these name it themselves or fall back to the platform's.
TextStyle _type({
  double? size,
  FontWeight? weight,
  Color? color,
  double? spacing,
}) => TextStyle(
  fontFamily: kFontFamily,
  fontFamilyFallback: kFontFallback,
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: spacing,
);

/// A button's label gives a little while the button is held.
Widget _give(BuildContext _, Set<WidgetState> states, Widget? child) =>
    PressScale(
      pressed: states.contains(WidgetState.pressed),
      child: child ?? const SizedBox.shrink(),
    );

/// Builds a ThemeData whose every colour comes from [KomeroColors], so light
/// and dark are the same code path with a different token set.
ThemeData komeroTheme(KomeroColors c, Brightness brightness) {
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.primary,
    onPrimary: c.primaryForeground,
    secondaryContainer: c.surfaceHover,
    onSecondaryContainer: c.text,
    secondary: c.accent,
    onSecondary: c.primaryForeground,
    error: c.error,
    onError: c.primaryForeground,
    surface: c.card,
    onSurface: c.text,
    surfaceContainerHighest: c.surfaceHover,
    outline: c.border,
    outlineVariant: c.borderStrong,
  );

  const radius = 12.0;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.card,
    canvasColor: c.card,
    dividerColor: c.border,
    extensions: [c],
    fontFamily: kFontFamily,
    fontFamilyFallback: kFontFallback,
    // A row darkens under the finger and clears after it. Material's ripple
    // spreads from the touch and is still going when the next page is up.
    splashFactory: TickSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: c.text.withValues(alpha: 0.06),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) =>
          const Icon(LucideIcons.chevron_left, size: 21),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final p in TargetPlatform.values)
          p: const PushPageTransitionsBuilder(),
      },
    ),
    // The same dark plate and rounded page the tabs have, on every screen: the
    // bar's shape carries the two corners down over the body.
    appBarTheme: AppBarTheme(
      backgroundColor: c.overlay,
      surfaceTintColor: Colors.transparent,
      foregroundColor: c.onOverlay,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: _type(
        size: 20,
        weight: FontWeight.w700,
        color: c.onOverlay,
        spacing: -0.4,
      ),
      shape: const PageCorners(),
    ),
    cardTheme: CardThemeData(
      color: c.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: c.border),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.textSecondary,
      textColor: c.text,
      subtitleTextStyle: _type(color: c.textSecondary, size: 13),
    ),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.textSecondary),
    // Material's tracking is Roboto's; Inter and FiraGO are spaced for reading
    // as they come.
    typography: Typography.material2021(
      englishLike: Typography.englishLike2021.apply(letterSpacingFactor: 0),
    ),
    textTheme: Typography.material2021(platform: TargetPlatform.android).black
        .apply(
          bodyColor: c.text,
          displayColor: c.text,
          fontFamily: kFontFamily,
          fontFamilyFallback: kFontFallback,
        )
        .copyWith(
          bodySmall: _type(color: c.textSecondary, size: 12),
          labelSmall: _type(color: c.textMuted, size: 11),
        ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceHover,
      hintStyle: _type(color: c.textMuted),
      labelStyle: _type(color: c.textSecondary),
      prefixIconColor: c.textMuted,
      suffixIconColor: c.textMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      // A filled well needs no outline; the ring is for focus and mistakes.
      border: FieldBorder(
        borderRadius: BorderRadius.circular(radius + 2),
        borderSide: BorderSide.none,
      ),
      enabledBorder: FieldBorder(
        borderRadius: BorderRadius.circular(radius + 2),
        borderSide: BorderSide.none,
      ),
      disabledBorder: FieldBorder(
        borderRadius: BorderRadius.circular(radius + 2),
        borderSide: BorderSide.none,
      ),
      focusedBorder: FieldBorder(
        borderRadius: BorderRadius.circular(radius + 2),
        borderSide: BorderSide(color: c.focusRing, width: 2),
      ),
      errorBorder: FieldBorder(
        borderRadius: BorderRadius.circular(radius + 2),
        borderSide: BorderSide(color: c.error),
      ),
      focusedErrorBorder: FieldBorder(
        borderRadius: BorderRadius.circular(radius + 2),
        borderSide: BorderSide(color: c.error, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            backgroundColor: c.primary,
            foregroundColor: c.primaryForeground,
            disabledBackgroundColor: c.textDisabled,
            // Height floor only — a Size.fromHeight minimum is Size(infinity, h),
            // which asserts the moment a button sits in a Row. Callers that want
            // full width stretch it (Column stretch, SizedBox, Expanded).
            minimumSize: const Size(64, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius + 2),
            ),
            textStyle: _type(size: 16, weight: FontWeight.w600, spacing: -0.2),
          ).copyWith(
            overlayColor: _pressed(c.overlay.withValues(alpha: 0.16)),
            foregroundBuilder: _give,
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            foregroundColor: c.text,
            backgroundColor: c.surfaceHover,
            side: BorderSide.none,
            minimumSize: const Size(64, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius + 2),
            ),
            textStyle: _type(size: 16, weight: FontWeight.w600, spacing: -0.2),
          ).copyWith(
            overlayColor: _pressed(c.text.withValues(alpha: 0.06)),
            foregroundBuilder: _give,
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style:
          TextButton.styleFrom(
            foregroundColor: c.primary,
            minimumSize: const Size(48, 48),
            textStyle: _type(size: 16, weight: FontWeight.w600),
          ).copyWith(
            overlayColor: _pressed(c.primary.withValues(alpha: 0.08)),
            foregroundBuilder: _give,
          ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.primary.withValues(alpha: 0.14),
      elevation: 0,
      height: 64,
      labelTextStyle: WidgetStatePropertyAll(
        _type(size: 11, weight: FontWeight.w500, color: c.textSecondary),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? c.primary
              : c.textMuted,
          size: 24,
        ),
      ),
    ),
    // Sheets are the app's only modal surface (see widgets/sheet.dart) — no
    // centre dialogs, because on a phone they sit under the thumb's reach and
    // behind the keyboard.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: c.overlay.withValues(alpha: 0.5),
      elevation: 0,
      showDragHandle: false, // the sheet draws its own, above its title
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius + 2),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surfaceHover,
      side: BorderSide.none,
      labelStyle: _type(color: c.textSecondary, size: 13),
      selectedColor: c.primary.withValues(alpha: 0.14),
      secondaryLabelStyle: _type(color: c.primary, size: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.overlay,
      contentTextStyle: _type(color: c.onOverlay, size: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius + 4),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.primary,
      linearTrackColor: c.surfaceHover,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => c.primaryForeground,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.textDisabled,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        // Material's default is 12 a side plus the tick's slot, which is more
        // chrome than a Georgian label can spare on a 360dp phone.
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8),
        ),
        textStyle: WidgetStatePropertyAll(
          _type(size: 14, weight: FontWeight.w600),
        ),
        side: const WidgetStatePropertyAll(BorderSide.none),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.primary : c.textSecondary,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? c.primary.withValues(alpha: 0.16)
              : c.surfaceHover,
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: c.primary,
      unselectedLabelColor: c.textMuted,
      indicatorColor: c.primary,
      dividerColor: c.border,
    ),
  );
}

WidgetStateProperty<Color?> _pressed(Color color) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.pressed) ? color : null,
    );

/// A bar whose colour runs on into the two corners below it, so the page under
/// it has a rounded top without being asked.
class PageCorners extends ShapeBorder {
  const PageCorners({this.radius = 24});

  final double radius;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final corner = Radius.circular(radius);

    return Path()
      ..addRect(rect)
      ..moveTo(rect.left, rect.bottom)
      ..lineTo(rect.left + radius, rect.bottom)
      ..arcToPoint(
        Offset(rect.left, rect.bottom + radius),
        radius: corner,
        clockwise: false,
      )
      ..close()
      ..moveTo(rect.right, rect.bottom)
      ..lineTo(rect.right, rect.bottom + radius)
      ..arcToPoint(
        Offset(rect.right - radius, rect.bottom),
        radius: corner,
        clockwise: false,
      )
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => PageCorners(radius: radius * t);
}

/// A filled field: the outline of one, drawn unbroken, with the label moving up
/// inside it instead of sitting in a gap on the edge.
class FieldBorder extends OutlineInputBorder {
  const FieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  FieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => FieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  FieldBorder scale(double t) =>
      FieldBorder(borderSide: borderSide.scale(t), borderRadius: borderRadius * t);

  // Also halfway between two states, or the gap would flash open.
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is FieldBorder ? _between(a, this, t) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is FieldBorder ? _between(this, b, t) : super.lerpTo(b, t);

  static FieldBorder _between(FieldBorder a, FieldBorder b, double t) =>
      FieldBorder(
        borderSide: BorderSide.lerp(a.borderSide, b.borderSide, t),
        borderRadius: BorderRadius.lerp(a.borderRadius, b.borderRadius, t)!,
      );

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);
}

/// What sits on the dark bar reads its colours from the dark palette, whatever
/// the app is in. Not for a control that opens a sheet: the sheet would take
/// the palette with it.
class OnBar extends StatelessWidget {
  const OnBar({super.key, required this.child});

  final Widget child;

  static final _theme = komeroDarkTheme;

  @override
  Widget build(BuildContext context) => Theme(data: _theme, child: child);
}

ThemeData get komeroLightTheme =>
    komeroTheme(KomeroColors.light, Brightness.light);
ThemeData get komeroDarkTheme =>
    komeroTheme(KomeroColors.dark, Brightness.dark);
