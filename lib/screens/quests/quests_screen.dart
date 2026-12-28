import 'package:flutter/material.dart';

import '../../audio/audio_manager.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/utils/score_format.dart';
import '../../game/quests/quest_service.dart';
import '../../state/app_scope.dart';
import '../../widgets/app_background.dart';
import '../../widgets/buttons/game_buttons.dart';
import '../../widgets/dialogs/app_dialogs.dart';

/// The three quests of the week, their progress and their rewards.
class QuestsScreen extends StatelessWidget {
  const QuestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = AppStrings.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AppServices services = AppScope.of(context);

    Future<void> claim(Quest quest) async {
      final int coins = await services.quests.claim(quest);
      if (coins <= 0) {
        return;
      }
      await services.wallet.add(coins);
      services.audio.play(GameSound.highScore);
      if (context.mounted) {
        showToast(context, '+$coins ${strings.t('shop.coinsName')}');
      }
    }

    return AppScaffold(
      child: ListenableBuilder(
        listenable: services.quests,
        builder: (BuildContext context, Widget? child) => Column(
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
                      strings.t('quests.title'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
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
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          '${strings.t('quests.daysLeft')}: '
                          '${services.quests.daysLeft}',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: palette.textMuted),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        for (final Quest quest in services.quests.quests)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.md),
                            child: _QuestCard(
                              quest: quest,
                              progress: services.quests.progressOf(quest),
                              claimed: services.quests.isClaimed(quest),
                              onClaim: () => claim(quest),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestCard extends StatelessWidget {
  const _QuestCard({
    required this.quest,
    required this.progress,
    required this.claimed,
    required this.onClaim,
  });

  final Quest quest;
  final int progress;
  final bool claimed;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppStrings strings = AppStrings.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool done = progress >= quest.target;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: palette.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  strings.t(quest.labelKey),
                  style: text.titleMedium,
                ),
              ),
              const Icon(Icons.paid_rounded, size: 16, color: AppColors.amber),
              const SizedBox(width: 4),
              Text('${quest.reward}', style: text.titleMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: progress / quest.target,
              minHeight: 10,
              color: done ? AppColors.mint : AppColors.violet,
              backgroundColor: palette.surfaceAlt,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${ScoreFormat.number(progress)} / '
            '${ScoreFormat.number(quest.target)}',
            style: text.labelMedium?.copyWith(color: palette.textMuted),
          ),
          if (claimed) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              strings.t('quests.claimed'),
              style: text.labelLarge,
            ),
          ] else if (done) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(
              label: strings.t('quests.claim'),
              icon: Icons.redeem_rounded,
              height: 46,
              onPressed: onClaim,
            ),
          ],
        ],
      ),
    );
  }
}
