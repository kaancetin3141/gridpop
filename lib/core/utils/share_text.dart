import '../../game/models/game_event.dart';
import '../constants/app_strings.dart';
import 'score_format.dart';

/// Builds the plain text a player can paste into any chat after a run.
///
/// Only the result is in it: no name, no device data and no link.
class ShareText {
  const ShareText._();

  static String forRun(
    AppStrings strings,
    GameEndSummary summary, {
    required DateTime date,
  }) {
    final int? level = summary.level;
    final String title = level == null
        ? '${strings.t(summary.mode.labelKey)}, ${strings.shortDate(date)}'
        : '${strings.t('adventure.level')} $level';
    return <String>[
      '${strings.t('app.name')} · $title',
      if (summary.hasStars)
        '${strings.t('share.stars')}: ${summary.stars}/3',
      '${strings.t('game.score')}: ${ScoreFormat.number(summary.score)}',
      '${strings.t('score.lines')}: ${summary.linesCleared} · '
          '${strings.t('game.combo')}: x${summary.bestCombo}',
    ].join('\n');
  }
}
