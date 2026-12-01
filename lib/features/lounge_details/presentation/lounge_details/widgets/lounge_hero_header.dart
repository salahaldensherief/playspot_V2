import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/extensions/date_time_extensions.dart';
import 'package:playspot/art_core/widgets/images/app_images.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';

import 'lounge_gallery_action.dart';

class LoungeHeroHeader extends StatelessWidget {
  final LoungeModel lounge;
  final String heroTag;
  const LoungeHeroHeader({
    super.key,
    required this.lounge,
    required this.heroTag,
  });

  bool _photoActionVisible(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    return settings == null || settings.currentExtent > settings.minExtent + 60;
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final hasImage = lounge.galleryImages.isNotEmpty;
    final localeCode = context.locale.languageCode;
    final opensStr = lounge.opensAt.toAppTimeString(locale: localeCode).trim();
    final closesStr =
        lounge.closesAt.toAppTimeString(locale: localeCode).trim();
    final hasHours = opensStr.isNotEmpty && closesStr.isNotEmpty;
    final location = lounge.location?.trim() ?? '';

    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasImage)
          Hero(
            tag: heroTag,
            child: AppImage(
              urlImg: lounge.galleryImages.first,
              fit: BoxFit.cover,
              borderRadius: 0,
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: colors.isDark
                    ? const [Color(0xFF172033), Color(0xFF0F172A)]
                    : const [
                        Color(0xFF1E3A8A),
                        Color(0xFF1E293B),
                        Color(0xFF0F172A),
                      ],
              ),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.onDarkSurface.withValues(alpha: 0.1),
                    border: Border.all(
                      color: colors.onDarkSurface.withValues(alpha: 0.18),
                    ),
                  ),
                  child: PlaySpotSvgIcon(
                    PlaySpotIcons.gamepad,
                    size: 42,
                    color: colors.onDarkSurface.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.45, 0.8, 1],
              colors: [
                Colors.black.withValues(alpha: hasImage ? 0.4 : 0.15),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.45),
                Colors.black.withValues(alpha: 0.78),
              ],
            ),
          ),
        ),
        if (hasImage && _photoActionVisible(context))
          PositionedDirectional(
            top: MediaQuery.paddingOf(context).top + 12,
            end: 12,
            child: LoungeGalleryAction(
              initialLounge: lounge,
              heroTag: heroTag,
            ),
          ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    text: lounge.name,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: colors.onDarkSurface,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    AppText(
                      text: location,
                      fontSize: 12.5,
                      color: colors.onDarkSurface.withValues(alpha: 0.85),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (hasHours) ...[
                    const SizedBox(height: 4),
                    AppText(
                      text:
                          '${AppStrings.openHours.tr()} $opensStr – $closesStr',
                      fontSize: 12,
                      color: colors.onDarkSurface.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w600,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
