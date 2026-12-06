import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';

class LoungeDetailPanel extends StatelessWidget {
  final String titleKey;
  final IconData icon;
  final Widget child;
  final bool collapsible;

  const LoungeDetailPanel({
    super.key,
    required this.titleKey,
    required this.icon,
    required this.child,
    this.collapsible = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final titleStyle = Theme.of(context).textTheme.titleSmall?.copyWith(
      color: colors.ink,
      fontWeight: FontWeight.w700,
    );
    return Container(
      padding: collapsible ? EdgeInsets.zero : const EdgeInsets.all(15),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
        boxShadow: colors.cardShadow,
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: colors.ink, height: 1.4),
        child: collapsible
            ? _buildCollapsible(context, colors, titleStyle)
            : _buildExpanded(colors, titleStyle),
      ),
    );
  }

  Widget _buildCollapsible(
    BuildContext context,
    PlaySpotColors colors,
    TextStyle? titleStyle,
  ) =>
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            iconColor: colors.accent,
            collapsedIconColor: colors.inkSecondary,
            leading: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.accentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: colors.accent),
            ),
            title: AppText(text: titleKey.tr(), style: titleStyle),
            children: [child],
          ),
        ),
      );

  Widget _buildExpanded(PlaySpotColors colors, TextStyle? titleStyle) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: colors.accent),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AppText(text: titleKey.tr(), style: titleStyle),
          ),
        ],
      ),
      const SizedBox(height: 10),
      child,
    ],
  );
}
