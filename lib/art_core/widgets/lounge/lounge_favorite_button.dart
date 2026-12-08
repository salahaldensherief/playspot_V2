import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../features/favorites/presentation/favorites_cubit.dart';
import '../../../features/favorites/presentation/favorites_state.dart';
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
        return SizedBox(
          width: 48,
          height: 48,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () =>
                  context.read<FavoritesCubit>().toggleFavorite(loungeId),
              child: Center(
                child: Container(
                  width: 32.w,
                  height: 32.w,
                  decoration: BoxDecoration(
                    color: colors.isDark
                        ? Colors.black.withValues(alpha: 0.45)
                        : Colors.white.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : colors.border,
                    ),
                  ),
                  child: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: isFavorite
                        ? colors.danger
                        : (colors.isDark
                              ? colors.onDarkSurface
                              : colors.inkSecondary),
                    size: 17.sp,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
