import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

/// A titled block of settings rows.
///
/// Extracted from the private `_buildSettingsGroup` in
/// `features/profile/presentation/settings/notification_settings_screen.dart` so
/// the per-lounge notification settings screen uses the same block instead of a
/// near-identical copy. Markup, type scale and spacing are unchanged.
class SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const SettingsGroup({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 10.h),
          child: AppText(
            text: title.toUpperCase(),
            fontSize: 12.sp,
            fontWeight: FontWeight.w700,
            color: colors.inkSecondary,
            letterSpacing: 1.0,
          ),
        ),
        PlaySpotSurfaceCard(
          borderRadius: 18,
          padding: EdgeInsets.zero,
          child: Column(children: children),
        ),
      ],
    );
  }
}
