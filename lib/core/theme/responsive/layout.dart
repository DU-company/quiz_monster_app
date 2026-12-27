import 'package:flutter/material.dart';

class AppLayout {
  const AppLayout();

  final double pagePadding = 20;
  final double gap = 12;
  final double settingsRowHeight = 81;
  final double quizRowHeight = 96;
  final double quizIconSize = 32;
  final double quizIconGap = 20;
  final double shortcutIconSize = 36;
  final double touchTarget = 48;
  final double buttonHeight = 58;
  final double buttonRadius = 14;
}

abstract class Breakpoints {
  static const double mobile = 600;
  static const double tablet = 1000;
  static const double desktop = 1190;

  static const double bottomSheet = 600;
}

extension LayoutExt on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);

  // 분할 화면에서는 전체 디스플레이가 아니라 앱에 할당된 공간으로 결정한다.
  bool get isTabletLandscape {
    final size = screenSize;
    return size.shortestSide >= Breakpoints.mobile &&
        size.width >= 800 &&
        size.width > size.height;
  }

  double get canvasMaxWidth =>
      isTabletLandscape ? double.infinity : Breakpoints.desktop;

  T layout<T>(T base, {T? mobile, T? tablet, T? desktop}) {
    if (screenSize.width < Breakpoints.mobile) {
      return mobile ?? base;
    } else if (screenSize.width < Breakpoints.tablet) {
      return tablet ?? base;
    } else {
      return desktop ?? base;
    }
  }
}
