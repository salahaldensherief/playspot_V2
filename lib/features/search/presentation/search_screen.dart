import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/chips/play_spot_filter_pill.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/cards/search_lounge_card.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'search_cubit.dart';
import 'search_state.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;
  String _searchQuery = "";

  bool _isOpenNowFilter = false;
  int _sortFilterIndex = 0; // 0: None, 1: Highest Rated, 2: Nearest

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _searchQuery = value.trim();
        });
        _runSearch();
      }
    });
  }

  void _resetAllFilters() {
    setState(() {
      _isOpenNowFilter = false;
      _sortFilterIndex = 0;
      _searchController.clear();
      _searchQuery = "";
    });
    _runSearch();
  }

  void _runSearch() {
    final sortType = _sortFilterIndex == 1 ? 'top_rated' : 'nearest';
    context.read<SearchCubit>().search(
      query: _searchQuery,
      isOpenOnly: _isOpenNowFilter,
      sortType: sortType,
    );
  }

  bool get _hasActiveFilters =>
      _isOpenNowFilter || _sortFilterIndex != 0 || _searchQuery.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context),
            SizedBox(height: 8.h),
            _buildCategories(),
            SizedBox(height: 12.h),
            Expanded(
              child: BlocBuilder<SearchCubit, SearchState>(
                buildWhen: (previous, current) =>
                    previous.status != current.status ||
                    previous.lounges != current.lounges,
                builder: (context, state) {
                  if (state.status == SearchStatus.loading &&
                      state.lounges.isEmpty) {
                    return const AppLoader(size: 40);
                  }

                  final lounges = state.lounges;

                  if (state.status == SearchStatus.failure) {
                    return AppStateView.error(onRetry: _runSearch);
                  }

                  if (lounges.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: EdgeInsets.all(24.w),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.search_off_outlined,
                              size: 64.sp,
                              color: colors.inkSecondary,
                            ),
                            SizedBox(height: 16.h),
                            AppText(
                              text: AppStrings.noLoungesFound.tr(),
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: colors.ink,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final sortLabel = _sortFilterIndex == 1
                      ? AppStrings.highestRated.tr()
                      : AppStrings.nearest.tr();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 10.h),
                        child: AppText(
                          text:
                              '${AppStrings.loungesFoundCount.tr(args: ['${lounges.length}'])} · ${AppStrings.sortedByLabel.tr(args: [sortLabel])}',
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: colors.inkMuted,
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                          itemCount: lounges.length + 1,
                          separatorBuilder: (context, index) =>
                              SizedBox(height: 12.h),
                          itemBuilder: (context, index) {
                            if (index == lounges.length) {
                              return const SafeBottomSpacer();
                            }
                            return SearchLoungeCard(lounge: lounges[index]);
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 16.w, 6.h),
      child: Row(
        children: [
          const BackButtonWidget(),
          SizedBox(width: 6.w),
          Expanded(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchController,
              builder: (context, value, child) {
                return AppTextField(
                  controller: _searchController,
                  hint: AppStrings.searchLoungesHint.tr(),
                  borderRadius: 999,
                  onChanged: _onSearchChanged,
                  prefixIcon: Icons.search_rounded,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 10.h,
                  ),
                  suffixIcon: value.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear,
                            color: colors.inkSecondary,
                            size: 18.sp,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                        )
                      : null,
                );
              },
            ),
          ),
          if (_hasActiveFilters) ...[
            SizedBox(width: 4.w),
            IconButton(
              onPressed: _resetAllFilters,
              tooltip: AppStrings.clearSearchFilters.tr(),
              icon: const Icon(Icons.filter_alt_off_outlined),
              color: colors.isDark ? colors.secondaryAccent : colors.accent,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategories() {
    final filters = [
      {'label': AppStrings.all.tr(), 'isAll': true},
      {'label': AppStrings.openNow.tr(), 'isOpenNow': true},
      {'label': AppStrings.highestRated.tr(), 'sortIndex': 1},
      {'label': AppStrings.nearest.tr(), 'sortIndex': 2},
    ];

    return SizedBox(
      height: 38.h,
      child: ListView.separated(
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (context, index) => SizedBox(width: 8.w),
        itemBuilder: (context, index) {
          final filter = filters[index];
          final String label = filter['label'] as String;

          bool isSelected = false;
          if (filter['isAll'] == true) {
            isSelected = !_isOpenNowFilter && _sortFilterIndex == 0;
          } else if (filter['isOpenNow'] == true) {
            isSelected = _isOpenNowFilter;
          } else if (filter['sortIndex'] != null) {
            isSelected = _sortFilterIndex == filter['sortIndex'];
          }

          return PlaySpotFilterPill(
            label: label,
            selected: isSelected,
            onTap: () {
              setState(() {
                if (filter['isAll'] == true) {
                  _isOpenNowFilter = false;
                  _sortFilterIndex = 0;
                } else if (filter['isOpenNow'] == true) {
                  _isOpenNowFilter = !_isOpenNowFilter;
                } else if (filter['sortIndex'] != null) {
                  final sortIdx = filter['sortIndex'] as int;
                  _sortFilterIndex = _sortFilterIndex == sortIdx ? 0 : sortIdx;
                }
              });
              _runSearch();
            },
          );
        },
      ),
    );
  }
}
