import 'package:material_ui/material_ui.dart';

/// 4-pt spacing grid and radius tokens for the Volt Bento layout system.
class VoltSpacing {
  VoltSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 10;
  static const double gap = 12;
  static const double screen = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double xxl = 32;

  static const double navHeight = 64;
  static const double navBottomMargin = 0;
  static const double navHorizontalMargin = 0;
  static const double maxContentWidth = 480;
  static const double minTapTarget = 48;

  static double scrollBottomPadding(BuildContext context, {bool withFloatingNav = false}) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return lg + (withFloatingNav ? 0 : safeBottom);
  }
}

class VoltRadius {
  VoltRadius._();

  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double hero = 24;
  static const double sheetTop = 28;
  static const double navPill = 36;
  static const double navItemPill = 26;
  static const double pill = 999;
}
