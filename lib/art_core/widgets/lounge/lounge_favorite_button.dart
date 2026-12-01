import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../features/favorites/presentation/favorites_cubit.dart';
import '../../../features/favorites/presentation/favorites_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/play_spot_theme.dart';

class LoungeFavoriteButton extends StatelessWidget {
  final String loungeId;
  const LoungeFavoriteButton({super.key, required this.loungeId});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocSelector<FavoritesCubit, FavoritesState, bool>(
      selector: (state) => state.favoriteIds.contains(loungeId),
      builder: (context, isFavorite) {
        return GestureDetector(
          onTap: () => context.read<FavoritesCubit>().toggleFavorite(loungeId),
          child: Container(
            padding: EdgeInsets.all(6.w),
            decoration: BoxDecoration(
              color: colors.isDark
                  ? Colors.black.withValues(alpha: 0.4)
                  : colors.surface.withValues(alpha: 0.94),
              shape: BoxShape.circle,
              border: Border.all(
                color: colors.isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : colors.border,
              ),
              boxShadow: colors.isDark
                  ? null
                  : [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.10),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              color: isFavorite
                  ? (colors.isDark ? AppColors.danger : colors.danger)
                  : (colors.isDark ? AppColors.white : colors.inkSecondary),
              size: 18.sp,
            ),
          ),
        );
      },
    );
  }
}
