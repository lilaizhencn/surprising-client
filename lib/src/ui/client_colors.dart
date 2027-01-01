import 'package:material_ui/material_ui.dart';

abstract final class ClientColors {
  static const foreground = Color(0xFFFFFFFF);
  static const muted = Color(0xFFB4B4BC);
  static const background = Color(0xFF000000);
  static const surface = Color(0xFF070708);
  static const surfaceRaised = Color(0xFF111113);
  static const border = Color(0xFF30333A);
  static const primary = Color(0xFF00E5FF);
  static const secondary = Color(0xFF7C4DFF);
  static const positive = Color(0xFF00E699);
  static const negative = Color(0xFFFF4D6D);
  static const warning = Color(0xFFFFB800);
  static Color warningFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? warning
      : const Color(0xFF895000);
}
