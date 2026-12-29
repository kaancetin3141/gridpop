import 'package:flutter/material.dart';

import '../../audio/audio_manager.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/visual_style.dart';
import '../../core/utils/responsive.dart';
import '../../game/events/event_service.dart';
import '../../game/widgets/painting/skin_preview_painter.dart';
import '../../shop/shop_item.dart';
import '../../state/app_scope.dart';
import '../../widgets/app_background.dart';
import '../../widgets/buttons/game_buttons.dart';
import '../../widgets/dialogs/app_dialogs.dart';
import '../../widgets/animations/motion.dart';

/// The weekly event: stars so far, where they come from and the reward road.
class EventScreen extends StatelessWidget {
  const EventScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = AppStrings.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AppServices services = AppScope.of(context);
    final EventService event = services.event;

    Future<void> claim(EventTier tier) async {
      final BlockSkin? skin = tier.skin;
      final bool winsSkin =
          skin != null && !services.inventory.ownsSkin(skin);
      if (!await event.claim(tier)) {
        return;
      }
      if (winsSkin) {
        await services.inventory.addSkin(skin);
      } else {
        await services.wallet.add(tier.coins);
      }
      services.audio.play(GameSound.highScore);
      if (context.mounted) {
        showToast(
          context,
          winsSkin
              ? strings.t('shop.skinReady')
              : '+${tier.coins} ${strings.t('shop.coinsName')}',
        );
      }
    }

    return AppScaffold(
      child: ListenableBuilder(
        listenable: Listenable.merge(
          <Listenable>[event, services.inventory],
        ),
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
                      strings.t('event.title'),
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
                        _Hero(event: event),
                        const SizedBox(height: AppSpacing.lg),
                        for (final EventTier tier in EventService.tiers)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: _TierRow(
                              tier: tier,
                              points: event.points,
                              claimed: event.isClaimed(tier),
                              winsSkin: tier.skin != null &&
                                  !services.inventory.ownsSkin(tier.skin!),
                              onClaim: () => claim(tier),
                            ),
                          ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          strings.t('event.how'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (final EventSource source in EventSource.values)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: <Widget>[
                                Expanded(child: Text(strings.t(source.labelKey))),
                                if (source == event.doubled)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Text(
                                      strings.t('event.double'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(color: palette.textMuted),
                                    ),
                                  ),
                                const Icon(
                                  Icons.star_rounded,
                                  size: 18,
                                  color: AppColors.amber,
                                ),
                                const SizedBox(width: 2),
                                SizedBox(
                                  width: 30,
                                  child: Text(
                                    '+${event.pointsPer(source)}',
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                              ],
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

/// Night stage with the reward blocks, the star count and the days left.
class _Hero extends StatelessWidget {
  const _Hero({required this.event});

  final EventService event;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = AppStrings.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final EventTier? next = event.next;
    final int goal = next?.points ?? EventService.tiers.last.points;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF141038), Color(0xFF3A1D78)],
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const ExcludeSemantics(
            child: Center(
              child: CustomPaint(
                size: Size(230, 56),
                painter: SkinPreviewPainter(BlockStyle.galaxy),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            strings.t('event.hint'),
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.star_rounded, color: AppColors.amber),
                  const SizedBox(width: 4),
                  Text(
                    next == null ? '${event.points}' : '${event.points} / $goal',
                    style: text.titleMedium?.copyWith(color: Colors.white),
                  ),
                ],
              ),
              Text(
                '${strings.t('quests.daysLeft')}: ${event.daysLeft}',
                style: text.labelMedium?.copyWith(color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: (event.points / goal).clamp(0, 1).toDouble(),
              minHeight: 10,
              color: AppColors.amber,
              backgroundColor: Colors.white24,
            ),
          ),
        ],
      ),
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow({
    required this.tier,
    required this.points,
    required this.claimed,
    required this.winsSkin,
    required this.onClaim,
  });

  final EventTier tier;
  final int points;
  final bool claimed;
  final bool winsSkin;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppStrings strings = AppStrings.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool ready = !claimed && points >= tier.points;

    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: ready ? palette.accent : palette.outline,
          width: ready ? 2 : 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.star_rounded, size: 20, color: AppColors.amber),
          const SizedBox(width: 4),
          SizedBox(width: 40, child: Text('${tier.points}', style: text.titleSmall)),
          Expanded(
            child: winsSkin
                ? Row(
                    children: <Widget>[
                      ExcludeSemantics(
                        child: CustomPaint(
                          size: const Size(32, 32),
                          painter: SkinPreviewPainter(tier.skin!.block),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          strings.t('event.skinReward'),
                          style: text.titleSmall,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: <Widget>[
                      const Icon(
                        Icons.paid_rounded,
                        size: 20,
                        color: AppColors.gold,
                      ),
                      const SizedBox(width: 6),
                      Text('${tier.coins}', style: text.titleMedium),
                    ],
                  ),
          ),
          const SizedBox(width: 8),
          if (ready)
            Pressable(
              onTap: onClaim,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.indigo,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  strings.t('event.claim'),
                  style: text.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            )
          else
            Icon(
              claimed ? Icons.check_circle_rounded : Icons.lock_rounded,
              semanticLabel:
                  strings.t(claimed ? 'quests.claimed' : 'event.locked'),
              color: claimed ? AppColors.mint : palette.textMuted,
            ),
        ],
      ),
    );
  }
}
