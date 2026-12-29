import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/score_format.dart';
import '../../../game/adventure/adventure_level.dart';
import '../../../game/services/game_controller.dart';
import '../../adventure/adventure_screen.dart';

/// Goal and piece budget of the running Adventure level.
class AdventureGoalBar extends StatelessWidget {
  const AdventureGoalBar({
    super.key,
    required this.controller,
    this.compact = false,
  });

  final GameController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AdventureLevel? level = controller.level;
    if (level == null) {
      return const SizedBox.shrink();
    }
    final AppPalette palette = AppPalette.of(context);
    final AppStrings strings = AppStrings.of(context);
    final TextStyle? style = Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(color: palette.text, fontWeight: FontWeight.w800);
    final int left = controller.movesLeft;

    return Container(
      padding:
          EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 3 : 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: palette.outline),
      ),
      child: Row(
        children: <Widget>[
          Icon(adventureGoalIcon(level.goal), size: 16, color: palette.text),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${strings.t(level.goal.labelKey)} '
              '${ScoreFormat.number(controller.levelProgress)}/'
              '${ScoreFormat.number(level.target)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${strings.t('adventure.movesLeft')}: $left',
            style: left <= 3
                ? style?.copyWith(
                    color: palette.isDark
                        ? AppColors.coral
                        : AppColors.deep(AppColors.coral, lightness: 0.38),
                  )
                : style,
          ),
        ],
      ),
    );
  }
}
