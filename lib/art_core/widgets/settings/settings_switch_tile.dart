import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

/// A settings row with a trailing switch.
///
/// Extracted from the private `_buildSettingTile` in
/// `features/profile/presentation/settings/notification_settings_screen.dart`.
/// Same 56px minimum height, same 15.w/12.h padding, same adaptive switch and
/// accent track, same disabled treatment.
///
/// The original took an `icon` parameter it never rendered; that parameter is
/// dropped here rather than carried across, because a required argument that does
/// nothing invites someone to pass the wrong one and expect it to show.
class SettingsSwitchTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool showBorder;
  final bool isEnabled;

  /// When the row is disabled, whether the switch keeps showing [value] or is
  /// drawn as off.
  ///
  /// Defaults to false, which is the original behaviour of the notification
  /// settings screen: a category switch under a disabled master reads as off,
  /// because nothing will be delivered.
  ///
  /// The per-lounge follow settings pass true instead. There the master switch
  /// mutes the lounge without rewriting the individual types, so drawing them
  /// all as off would misreport what the user gets back when they unmute.
  final bool showStoredValueWhenDisabled;

  const SettingsSwitchTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.showBorder = false,
    this.isEnabled = true,
    this.showStoredValueWhenDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return IgnorePointer(
      ignoring: !isEnabled,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: isEnabled ? 1.0 : 0.4,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(
            border: showBorder
                ? Border(top: BorderSide(color: colors.border))
                : null,
          ),
          padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 12.h),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: title,
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.w600,
                      color: colors.ink,
                    ),
                    SizedBox(height: 2.h),
                    AppText(
                      text: subtitle,
                      fontSize: 12.sp,
                      color: colors.inkSecondary,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Switch.adaptive(
                value: isEnabled
                    ? value
                    : (showStoredValueWhenDisabled ? value : false),
                onChanged: isEnabled ? onChanged : null,
                activeThumbColor: Colors.white,
                activeTrackColor: colors.accent,
                inactiveThumbColor: colors.inkMuted,
                inactiveTrackColor: colors.surfaceSubtle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
