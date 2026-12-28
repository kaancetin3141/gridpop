import 'package:flutter/material.dart';

import '../../audio/audio_manager.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../game/adventure/adventure_level.dart';
import '../../game/adventure/adventure_service.dart';
import '../../game/models/game_mode.dart';
import '../../state/app_scope.dart';
import '../../widgets/animations/motion.dart';
import '../../widgets/app_background.dart';
import '../../widgets/buttons/game_buttons.dart';
import '../game/game_screen.dart';

/// Icon that stands for [goal] on the level list and in the play screen.
IconData adventureGoalIcon(AdventureGoal goal) => switch (goal) {
      AdventureGoal.lines => Icons.stacked_line_chart_rounded,
      AdventureGoal.score => Icons.bolt_rounded,
      AdventureGoal.gems => Icons.diamond_rounded,
    };

/// Level map of the Adventure mode.
class AdventureScreen extends StatelessWidget {
  const AdventureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = AppStrings.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AppServices services = AppScope.of(context);
    final AdventureService adventure = services.adventure;

    void play(int level) {
      services.audio.play(GameSound.buttonClick);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) =>
              GameScreen(mode: GameMode.adventure, level: level),
        ),
      );
    }

    return AppScaffold(
      child: ListenableBuilder(
        listenable: adventure,
        builder: (BuildContext context, Widget? child) {
          final AdventureLevel current =
              AdventureCatalog.byNumber(adventure.currentLevel)!;
          return Column(
            children: <Widget>[
              Padding(
                padding: Responsive.pagePadding(context),
                child: Row(
                  children: <Widget>[
                    IconPillButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: strings.t('common.back'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        strings.t('modes.adventure'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    const Icon(
                      Icons.star_rounded,
                      color: AppColors.starActive,
                      size: 20,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${adventure.totalStars}/${AdventureCatalog.count * 3}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            '${strings.t('adventure.level')} '
                            '${current.number}: '
                            '${strings.t(current.goal.labelKey)} '
                            '${current.target}',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: palette.textMuted),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          PrimaryButton(
                            label: '${strings.t('common.play')} '
                                '${current.number}',
                            icon: Icons.play_arrow_rounded,
                            onPressed: () => play(current.number),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          GridView.extent(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            maxCrossAxisExtent: 84,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.86,
                            children: <Widget>[
                              for (final AdventureLevel level
                                  in AdventureCatalog.all)
                                _LevelTile(
                                  level: level,
                                  stars: adventure.starsOf(level.number),
                                  unlocked:
                                      adventure.isUnlocked(level.number),
                                  current: level == current,
                                  onTap: () => play(level.number),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.level,
    required this.stars,
    required this.unlocked,
    required this.current,
    required this.onTap,
  });

  final AdventureLevel level;
  final int stars;
  final bool unlocked;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppStrings strings = AppStrings.of(context);
    final Color ink = unlocked ? palette.text : palette.textMuted;

    return Semantics(
      button: true,
      enabled: unlocked,
      label: '${strings.t('adventure.level')} ${level.number}, '
          '${unlocked ? '$stars/3' : strings.t('adventure.locked')}',
      excludeSemantics: true,
      child: Pressable(
        enabled: unlocked,
        onTap: unlocked ? onTap : null,
        child: Container(
          decoration: BoxDecoration(
            color: unlocked ? palette.surface : palette.surfaceAlt,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: current ? AppColors.amber : palette.outline,
              width: current ? 2.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                unlocked ? adventureGoalIcon(level.goal) : Icons.lock_rounded,
                size: 15,
                color: palette.textMuted,
              ),
              Text(
                '${level.number}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w900,
                    ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int i = 0; i < 3; i++)
                    Icon(
                      i < stars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 14,
                      color: i < stars
                          ? AppColors.starActive
                          : palette.textMuted,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
