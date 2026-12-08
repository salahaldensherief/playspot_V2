import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../theme/play_spot_theme.dart';

class AppDivider extends StatelessWidget {
  final double? verticalPadding;
  final Color? color;

  const AppDivider({super.key, this.verticalPadding, this.color});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding ?? 16.h),
      child: Divider(color: color ?? colors.border, thickness: 1),
    );
  }
}
