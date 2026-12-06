import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../profile_cubit.dart';
import '../profile_state.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      buildWhen: (previous, current) => previous.user != current.user,
      builder: (context, state) {
        final user = state.user;
        final profileImageUrl = user?.avatarUrl;
        final name = user?.name ?? AppStrings.guestUser.tr();
        final phone = user?.phone ?? "";
        final parts = name
            .trim()
            .split(RegExp(r'\s+'))
            .where((e) => e.isNotEmpty)
            .take(2)
            .toList();
        final initials = parts.isNotEmpty
            ? parts.map((e) => e[0]).join().toUpperCase()
            : "U";

        final colors = PlaySpotColors.of(context);

        return Row(
          children: [
            Container(
              width: 80.w,
              height: 80.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: colors.primaryGradient,
              ),
              alignment: Alignment.center,
              child:
                  profileImageUrl != null && profileImageUrl.trim().isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(40.w),
                      child: CachedNetworkImage(
                        imageUrl: profileImageUrl.trim(),
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        memCacheWidth: 160,
                        memCacheHeight: 160,
                        placeholder: (context, url) => const AppLoader(
                          size: 22,
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                        errorWidget: (context, url, error) => AppText(
                          text: initials,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    )
                  : AppText(
                      text: initials,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    text: name,
                    fontSize: 22.sp,
                    fontWeight: FontWeight.bold,
                    color: colors.ink,
                    textAlign: TextAlign.start,
                  ),
                  SizedBox(height: 4.h),
                  AppText(
                    text: phone,
                    fontSize: 14.sp,
                    color: colors.inkSecondary,
                    textAlign: TextAlign.start,
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: () async {
                final result = await context.pushNamed(RouterKeys.editProfile);
                if (result == true && context.mounted) {
                  context.read<ProfileCubit>().getUserData();
                }
              },
              borderRadius: BorderRadius.circular(999),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Center(
                  child: Container(
                    width: 38.w,
                    height: 38.w,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.border),
                      boxShadow: colors.cardShadow,
                    ),
                    child: Icon(
                      TablerIcons.pencil,
                      color: colors.inkSecondary,
                      size: 18.sp,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
