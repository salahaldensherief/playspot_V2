import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

import '../../domain/entities/tournament_entity.dart';

class BracketMatchNode extends StatefulWidget {
  final TournamentMatchEntity match;
  final VoidCallback onTap;

  const BracketMatchNode({super.key, required this.match, required this.onTap});

  @override
  State<BracketMatchNode> createState() => _BracketMatchNodeState();
}

class _BracketMatchNodeState extends State<BracketMatchNode> {
  bool _showPlayer1Name = false;
  bool _showPlayer2Name = false;

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final match = widget.match;
    final bool hasWinner = match.winnerId?.isNotEmpty == true;
    final bool p1IsWinner = hasWinner && match.winnerId == match.player1Id;
    final bool p2IsWinner = hasWinner && match.winnerId == match.player2Id;
    final bool p1IsLoser = hasWinner && match.player1Id != null && !p1IsWinner;
    final bool p2IsLoser = hasWinner && match.player2Id != null && !p2IsWinner;
    final bool isInProgress = match.status == MatchStatus.inProgress;

    return GestureDetector(
      onLongPress: widget.onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildAvatarWidget(
            colors: colors,
            name: match.player1Name,
            avatar: match.player1Avatar,
            score: match.player1Score,
            isWinner: p1IsWinner,
            isLoser: p1IsLoser,
            showName: _showPlayer1Name,
            isTopPlayer: true,
            onTap: () {
              setState(() {
                _showPlayer1Name = !_showPlayer1Name;
              });
            },
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isInProgress ? colors.coralSoft : colors.accentSoft,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: isInProgress
                    ? colors.coral
                    : colors.accent.withValues(alpha: 0.45),
                width: 1,
              ),
            ),
            child: AppText(
              text: isInProgress ? AppStrings.liveNow.tr() : AppStrings.vs.tr(),
              style: TextStyle(
                color: isInProgress ? colors.coral : colors.accent,
                fontSize: 7,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          _buildAvatarWidget(
            colors: colors,
            name: match.player2Name,
            avatar: match.player2Avatar,
            score: match.player2Score,
            isWinner: p2IsWinner,
            isLoser: p2IsLoser,
            showName: _showPlayer2Name,
            isTopPlayer: false,
            onTap: () {
              setState(() {
                _showPlayer2Name = !_showPlayer2Name;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarWidget({
    required PlaySpotColors colors,
    required String? name,
    required String? avatar,
    required int? score,
    required bool isWinner,
    required bool isLoser,
    required bool showName,
    required bool isTopPlayer,
    required VoidCallback onTap,
  }) {
    final displayName =
        name ?? (widget.match.isBye ? AppStrings.bye : AppStrings.player).tr();

    final Color borderColor = isWinner
        ? colors.success
        : isLoser
        ? colors.danger
        : colors.accent;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Stack(
            alignment: AlignmentDirectional.topEnd,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surface,
                  border: Border.all(
                    color: borderColor,
                    width: isWinner || isLoser ? 2.5 : 1.5,
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.all(isWinner || isLoser ? 1.5 : 0),
                  child: ClipOval(
                    child: avatar != null && avatar.isNotEmpty
                        ? Image.network(
                            avatar,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _defaultAvatar(colors),
                          )
                        : _defaultAvatar(colors),
                  ),
                ),
              ),
              if (score != null)
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: isWinner
                          ? colors.success
                          : isLoser
                          ? colors.danger
                          : colors.accent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: colors.surface, width: 1),
                    ),
                    child: AppText(
                      text: '$score',
                      style: TextStyle(
                        color: colors.onAccent,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (showName)
          Positioned(
            bottom: isTopPlayer ? 42 : null,
            top: !isTopPlayer ? 42 : null,
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 100),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: isWinner
                        ? colors.success
                        : isLoser
                        ? colors.danger
                        : colors.borderStrong,
                  ),
                  boxShadow: colors.cardShadow,
                ),
                child: AppText(
                  text: displayName,
                  style: TextStyle(
                    color: isWinner
                        ? colors.success
                        : isLoser
                        ? colors.danger
                        : colors.ink,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _defaultAvatar(PlaySpotColors colors) {
    return Container(
      color: colors.surfaceSunken,
      child: Icon(
        TablerIcons.user,
        size: 22,
        color: colors.inkSecondary,
      ),
    );
  }
}
