import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/images/app_images.dart';
import 'package:playspot/features/lounge_details/data/models/extra_model.dart';
import 'package:playspot/art_core/widgets/canteen/canteen_category_bar.dart';

import '../lounge_details_cubit.dart';
import '../lounge_details_state.dart';

/// True adds the selected items, false continues without them, null cancels.
class BookingCanteenOfferDialog extends StatefulWidget {
  const BookingCanteenOfferDialog({super.key});

  @override
  State<BookingCanteenOfferDialog> createState() =>
      _BookingCanteenOfferDialogState();
}

class _BookingCanteenOfferDialogState extends State<BookingCanteenOfferDialog> {
  String selectedCategory = 'all';

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      height: math.min(MediaQuery.sizeOf(context).height * .88, 720),
      constraints: const BoxConstraints(maxWidth: 600),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.canvas,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: BlocBuilder<LoungeDetailsCubit, LoungeDetailsState>(
        buildWhen: (a, b) =>
            a.extras != b.extras || a.selectedExtras != b.selectedExtras,
        builder: (context, state) {
          final items = state.extras.where((item) => item.isAvailable).toList();
          final categories = items.map((item) => item.category).toSet();
          final visibleItems = selectedCategory == 'all'
              ? items
              : items
                    .where((item) => item.category == selectedCategory)
                    .toList();
          final count = items.fold<int>(
            0,
            (sum, item) => sum + (state.selectedExtras[item.id] ?? 0),
          );
          final total = items.fold<double>(
            0,
            (sum, item) =>
                sum + item.price * (state.selectedExtras[item.id] ?? 0),
          );
          return Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 10),
              const _OfferHeader(),
              if (categories.length > 1) ...[
                const SizedBox(height: 14),
                CanteenCategoryBar(
                  selectedCategory: selectedCategory,
                  hasCombos: false,
                  categories: categories,
                  onSelectCategory: (value) =>
                      setState(() => selectedCategory = value),
                ),
              ],
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: AppText(
                        text: AppStrings.bookingCanteenOfferSection.tr(),
                        color: colors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AppText(
                      text: AppStrings.canteenItemCount.tr(
                        namedArgs: {'count': '${items.length}'},
                      ),
                      color: colors.inkSecondary,
                      fontSize: 12,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
                  itemCount: visibleItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _OfferItem(
                    item: visibleItems[index],
                    quantity: state.selectedExtras[visibleItems[index].id] ?? 0,
                  ),
                ),
              ),
              _OfferFooter(count: count, total: total),
            ],
          );
        },
      ),
    );
  }
}

class _OfferHeader extends StatelessWidget {
  const _OfferHeader();

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 10, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: colors.metallicHeaderGradient,
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFF93C5FD),
                size: 17,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: AppText(
                  text: AppStrings.bookingCanteenOfferEyebrow.tr(),
                  color: const Color(0xFF93C5FD),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                tooltip: AppStrings.close.tr(),
                onPressed: () => Navigator.of(context).pop(),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
          AppText(
            text: AppStrings.bookingCanteenOfferTitle.tr(),
            color: colors.onDarkSurface,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
          const SizedBox(height: 5),
          AppText(
            text: AppStrings.bookingCanteenOfferSubtitle.tr(),
            color: colors.onDarkMuted,
            fontSize: 13,
            height: 1.35,
          ),
        ],
      ),
    );
  }
}

class _OfferItem extends StatelessWidget {
  const _OfferItem({required this.item, required this.quantity});

  final ExtraModel item;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final name = context.locale.languageCode == 'ar'
        ? item.nameAr
        : item.nameEn;
    final fallback = Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        item.category == 'drinks'
            ? Icons.local_drink_outlined
            : Icons.restaurant_outlined,
        color: colors.accent,
      ),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: quantity > 0 ? colors.accent : colors.border,
          width: quantity > 0 ? 1.4 : 1,
        ),
        boxShadow: colors.cardShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final details = Row(
            children: [
              if (item.imageUrl case final imageUrl?)
                AppImage(
                  urlImg: imageUrl,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  borderRadius: 12,
                  errorWidget: fallback,
                )
              else
                fallback,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      color: colors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                    const SizedBox(height: 5),
                    AppText(
                      text:
                          '${item.price.toStringAsFixed(2)} ${AppStrings.egpSymbol.tr()}',
                      color: colors.accent,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ],
                ),
              ),
            ],
          );
          final selector = _QuantityControl(item: item, quantity: quantity);
          if (constraints.maxWidth < 350 ||
              MediaQuery.textScalerOf(context).scale(14) > 19) {
            return Column(
              children: [
                details,
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: selector,
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: details),
              selector,
            ],
          );
        },
      ),
    );
  }
}

class _QuantityControl extends StatelessWidget {
  const _QuantityControl({required this.item, required this.quantity});

  final ExtraModel item;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final cubit = context.read<LoungeDetailsCubit>();
    if (quantity == 0) {
      return AppButton(
        content: ButtonContent(
          label: AppStrings.bookingCanteenOfferAddItem.tr(),
          icon: Icon(Icons.add_rounded, size: 16, color: colors.accent),
        ),
        buttonConfig: ButtonConfig(
          height: 44,
          backgroundColor: colors.accentSoft,
          borderColor: colors.accent.withValues(alpha: 0.35),
          borderRadius: 999,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: TextStyle(
            color: colors.accent,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        behavior: ButtonBehavior.tap(
          onTap: () => cubit.updateExtraQuantity(item.id, 1),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: AppStrings.canteenRemoveItem.tr(),
            onPressed: () => cubit.updateExtraQuantity(item.id, -1),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.remove_rounded, color: colors.accent),
          ),
          AppText(
            text: '$quantity',
            color: colors.ink,
            fontWeight: FontWeight.w800,
          ),
          IconButton(
            tooltip: AppStrings.canteenAddItem.tr(),
            onPressed: quantity < 99
                ? () => cubit.updateExtraQuantity(item.id, 1)
                : null,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.add_rounded, color: colors.accent),
          ),
        ],
      ),
    );
  }
}

class _OfferFooter extends StatelessWidget {
  const _OfferFooter({required this.count, required this.total});

  final int count;
  final double total;

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsetsDirectional.fromSTEB(
        20,
        12,
        20,
        math.max(MediaQuery.viewPaddingOf(context).bottom, 12),
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: AppText(
                  text: count == 0
                      ? AppStrings.bookingCanteenOfferNothingSelected.tr()
                      : AppStrings.canteenSelectedCount.tr(
                          namedArgs: {'count': '$count'},
                        ),
                  color: colors.inkSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (count > 0)
                AppText(
                  text:
                      '${total.toStringAsFixed(2)} ${AppStrings.egpSymbol.tr()}',
                  color: colors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppText(
              text: AppStrings.bookingCanteenOfferPriceNote.tr(),
              color: colors.inkSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 10),
          AppButton(
            content: ButtonContent(
              label: AppStrings.bookingCanteenOfferAdd.tr(),
            ),
            behavior: ButtonBehavior.tap(
              isEnabled: count > 0,
              onTap: count > 0 ? () => Navigator.of(context).pop(true) : null,
            ),
            buttonConfig: ButtonConfig(
              width: double.infinity,
              height: 48,
              gradient: count > 0 ? colors.primaryGradient : null,
              backgroundColor: colors.surfaceSubtle,
              borderRadius: 999,
              textStyle: TextStyle(
                color: count > 0 ? colors.onAccent : colors.inkMuted,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          AppButton(
            content: ButtonContent(
              label: AppStrings.bookingCanteenOfferNoThanks.tr(),
            ),
            behavior: ButtonBehavior.tap(
              onTap: () => Navigator.of(context).pop(false),
            ),
            buttonConfig: ButtonConfig(
              width: double.infinity,
              height: 46,
              backgroundColor: colors.surfaceSubtle,
              borderColor: colors.border,
              borderRadius: 999,
              textStyle: TextStyle(
                color: colors.inkSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
