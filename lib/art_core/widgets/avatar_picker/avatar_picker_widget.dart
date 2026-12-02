import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import '../images/app_images.dart';

class AvatarPickerWidget extends StatelessWidget {
  final File? avatarFile;
  final String? imageUrl;
  final VoidCallback onTap;
  final double radius;

  const AvatarPickerWidget({
    super.key,
    required this.avatarFile,
    this.imageUrl,
    required this.onTap,
    this.radius = 52,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final file = avatarFile;
    final trimmedUrl = imageUrl?.trim();
    final hasRemoteImage = trimmedUrl != null && trimmedUrl.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: AlignmentDirectional.bottomEnd,
        children: [
          Container(
            padding: EdgeInsets.all(3.5.r),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: colors.accent.withValues(alpha: 0.28),
                width: 1.5,
              ),
              boxShadow: colors.cardShadow,
            ),
            child: CircleAvatar(
              radius: radius.r,
              backgroundColor: colors.accentSoft,
              backgroundImage: file != null ? FileImage(file) : null,
              child: file == null
                  ? (hasRemoteImage
                        ? AppImage(
                            urlImg: trimmedUrl,
                            width: radius * 2.r,
                            height: radius * 2.r,
                            fit: BoxFit.cover,
                            boxShape: BoxShape.circle,
                          )
                        : Icon(
                            Icons.person_rounded,
                            size: (radius * 0.92).sp,
                            color: colors.accent,
                          ))
                  : null,
            ),
          ),
          PositionedDirectional(
            bottom: 2.h,
            end: 2.w,
            child: Container(
              width: 34.w,
              height: 34.w,
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
                border: Border.all(color: colors.surface, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                Icons.camera_alt_rounded,
                color: colors.onAccent,
                size: 16.sp,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
