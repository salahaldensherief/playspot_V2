import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../theme/play_spot_theme.dart';

class BackButtonWidget extends StatelessWidget {
  final VoidCallback? onPressed;
  final Color? color;
  final Color? backgroundColor;
  final IconData? icon;

  const BackButtonWidget({
    super.key,
    this.onPressed,
    this.color,
    this.backgroundColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Center(
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color:
              backgroundColor ??
              (colors.isDark
                  ? Colors.black.withValues(alpha: 0.5)
                  : colors.surface.withValues(alpha: 0.92)),
          borderRadius: BorderRadius.circular(10.r),
          border: colors.isDark ? null : Border.all(color: colors.border),
          boxShadow: colors.isDark ? const [] : colors.cardShadow,
        ),
        child: IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          icon: Icon(
            icon ?? Icons.arrow_back,
            color: color ?? colors.ink,
            size: 20,
          ),
          onPressed:
              onPressed ??
              () {
                if (context.canPop()) {
                  context.pop();
                } else if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
        ),
      ),
    );
  }
}
