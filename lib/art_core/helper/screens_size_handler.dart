import 'package:flutter/material.dart';

enum DeviceType { phone, tablet }

class DeviceTypeHelper {
  static const double compactPhoneBreakpoint = 340;
  static const double tabletBreakpoint = 600;
  static const double desktopBreakpoint = 900;

  /// Returns [DeviceType.tablet] if the device width is >= 600dp.
  static DeviceType getDeviceType(BuildContext context) {
    final width = MediaQuery.of(context).size.shortestSide;
    return width >= tabletBreakpoint ? DeviceType.tablet : DeviceType.phone;
  }

  /// Resolves responsive grid column counts across phone/tablet/desktop sizes.
  static int gridColumnCount(BuildContext context, {double textScale = 1.0}) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= desktopBreakpoint) return 4;
    if (width >= tabletBreakpoint) return 3;
    if (width < compactPhoneBreakpoint || textScale > 1.3) return 1;
    return 2;
  }

  static bool isTablet(BuildContext context) {
    return getDeviceType(context) == DeviceType.tablet;
  }

  static bool isPhone(BuildContext context) {
    return getDeviceType(context) == DeviceType.phone;
  }

  static Size getSize(BuildContext context) {
    if (isTablet(context)) {
      return const Size(800, 1500);
    }
    return const Size(375, 812);
  }
}
