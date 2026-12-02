import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';

import '../../app_strings.dart';
import '../../theme/play_spot_theme.dart';
import '../text/app_text.dart';

class LoungeStatusBadge extends StatefulWidget {
  final bool isOpen;
  const LoungeStatusBadge({super.key, required this.isOpen});

  @override
  State<LoungeStatusBadge> createState() => _LoungeStatusBadgeState();
}

class _LoungeStatusBadgeState extends State<LoungeStatusBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _scaleAnimation = Tween<double>(
      begin: 0.85,
      end: 1.25,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    if (widget.isOpen) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(LoungeStatusBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen != oldWidget.isOpen) {
      if (widget.isOpen) {
        _controller.repeat(reverse: true);
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LocaleCubit>();
    final colors = PlaySpotColors.of(context);
    final fg = widget.isOpen ? colors.success : colors.danger;
    final bg = widget.isOpen ? colors.successSoft : colors.dangerSoft;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: widget.isOpen
                ? ScaleTransition(
                    scale: _scaleAnimation,
                    child: Container(
                      width: 6.w,
                      height: 6.w,
                      decoration: BoxDecoration(
                        color: fg,
                        shape: BoxShape.circle,
                      ),
                    ),
                  )
                : Container(
                    width: 6.w,
                    height: 6.w,
                    decoration: BoxDecoration(
                      color: fg,
                      shape: BoxShape.circle,
                    ),
                  ),
          ),
          SizedBox(width: 5.w),
          AppText(
            text: widget.isOpen
                ? AppStrings.openNow.tr()
                : AppStrings.closed.tr(),
            fontSize: 10.5.sp,
            color: fg,
            fontWeight: FontWeight.w700,
          ),
        ],
      ),
    );
  }
}
