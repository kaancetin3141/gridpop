import 'package:flutter/foundation.dart';

import '../../core/constants/storage_keys.dart';
import '../../core/utils/date_keys.dart';
import '../../core/utils/safe_numbers.dart';
import '../../core/utils/seeded_random.dart';
import '../../storage/storage_manager.dart';

/// Counter a weekly quest watches.
enum QuestMetric { lines, pieces, score, games, bestCombo, dailies, levels }

/// What one finished run contributes to the weekly quests.
class QuestRun {
  const QuestRun({
    required this.lines,
    required this.pieces,
    required this.score,
    required this.bestCombo,
    this.daily = false,
    this.levelWon = false,
  });

  final int lines;
  final int pieces;
  final int score;
  final int bestCombo;

  /// The run was today's first finished Daily Challenge.
  final bool daily;

  /// The run won an Adventure level.
  final bool levelWon;

  /// Value of this run for [metric].
  int valueOf(QuestMetric metric) => switch (metric) {
        QuestMetric.lines => lines,
        QuestMetric.pieces => pieces,
        QuestMetric.score => score,
        QuestMetric.games => pieces > 0 ? 1 : 0,
        QuestMetric.bestCombo => bestCombo,
        QuestMetric.dailies => daily ? 1 : 0,
        QuestMetric.levels => levelWon ? 1 : 0,
      };
}

/// One quest of the catalogue.
class Quest {
  const Quest(this.id, this.metric, this.target, this.reward);

  final String id;
  final QuestMetric metric;
  final int target;

  /// Coins paid when the quest is claimed.
  final int reward;

  String get labelKey => 'quests.${metric.name}';
}

/// Three quests per week, the same ones for every player.
class QuestService extends ChangeNotifier {
  QuestService(this._storage, {DateTime Function() now = DateTime.now})
      : _now = now {
    _load();
  }

  static const int perWeek = 3;

  /// Every quest that can come up, at most one per metric in a week.
  static const List<Quest> pool = <Quest>[
    Quest('lines60', QuestMetric.lines, 60, 60),
    Quest('lines100', QuestMetric.lines, 100, 90),
    Quest('pieces200', QuestMetric.pieces, 200, 60),
    Quest('pieces350', QuestMetric.pieces, 350, 90),
    Quest('score10k', QuestMetric.score, 10000, 60),
    Quest('score20k', QuestMetric.score, 20000, 90),
    Quest('games10', QuestMetric.games, 10, 60),
    Quest('combo4', QuestMetric.bestCombo, 4, 70),
    Quest('dailies4', QuestMetric.dailies, 4, 90),
    Quest('levels3', QuestMetric.levels, 3, 80),
  ];

  final StorageManager _storage;
  final DateTime Function() _now;

  String _week = '';
  List<Quest> _quests = const <Quest>[];
  final Map<String, int> _progress = <String, int>{};
  final Set<String> _claimed = <String>{};

  /// Key of the Monday that starts the week of [date].
  static String weekKey(DateTime date) => DateKeys.key(
        DateTime(date.year, date.month, date.day - (date.weekday - 1)),
      );

  /// The quests of the week starting at [week].
  static List<Quest> questsFor(String week) {
    final List<Quest> shuffled = List<Quest>.of(pool);
    SeededRandom.fromString('$week#quests').shuffle(shuffled);
    final List<Quest> picked = <Quest>[];
    for (final Quest quest in shuffled) {
      if (picked.length < perWeek &&
          !picked.any((Quest q) => q.metric == quest.metric)) {
        picked.add(quest);
      }
    }
    return picked;
  }

  List<Quest> get quests {
    _roll();
    return _quests;
  }

  int progressOf(Quest quest) {
    _roll();
    final int value = _progress[quest.id] ?? 0;
    return value > quest.target ? quest.target : value;
  }

  bool isDone(Quest quest) => progressOf(quest) >= quest.target;

  bool isClaimed(Quest quest) {
    _roll();
    return _claimed.contains(quest.id);
  }

  bool canClaim(Quest quest) => isDone(quest) && !isClaimed(quest);

  int get claimableCount => quests.where(canClaim).length;

  int get doneCount => quests.where(isDone).length;

  /// Days until the next set of quests, at least one.
  int get daysLeft => 8 - _now().weekday;

  /// Adds a finished run to the quests of the current week.
  Future<void> record(QuestRun run) async {
    _roll();
    for (final Quest quest in _quests) {
      final int before = _progress[quest.id] ?? 0;
      final int value = run.valueOf(quest.metric);
      _progress[quest.id] = quest.metric == QuestMetric.bestCombo
          ? (value > before ? value : before)
          : before + value;
    }
    notifyListeners();
    await _persist();
  }

  /// Marks [quest] as paid and returns its coins, or 0 when it cannot be paid.
  Future<int> claim(Quest quest) async {
    if (!quests.contains(quest) || !canClaim(quest)) {
      return 0;
    }
    // Marked before the write, so a double tap can never pay twice.
    _claimed.add(quest.id);
    notifyListeners();
    await _persist();
    return quest.reward;
  }

  /// Starts a new week when the stored one is over.
  void _roll() {
    final String week = weekKey(_now());
    if (week == _week) {
      return;
    }
    _week = week;
    _quests = questsFor(week);
    _progress.clear();
    _claimed.clear();
  }

  void _load() {
    _roll();
    final Map<String, dynamic>? raw = _storage.getMap(StorageKeys.quests);
    if (raw == null || raw['week'] != _week) {
      return;
    }
    final Object? progress = raw['progress'];
    final Object? claimed = raw['claimed'];
    for (final Quest quest in _quests) {
      if (progress is Map<String, dynamic>) {
        final int value = jsonInt(progress[quest.id]) ?? 0;
        _progress[quest.id] = value < 0 ? 0 : value;
      }
      if (claimed is List && claimed.contains(quest.id)) {
        _claimed.add(quest.id);
      }
    }
  }

  Future<void> _persist() => _storage.setMap(
        StorageKeys.quests,
        <String, dynamic>{
          'week': _week,
          'progress': _progress,
          'claimed': _claimed.toList(growable: false),
        },
      );

  Future<void> reset() async {
    _progress.clear();
    _claimed.clear();
    await _storage.remove(StorageKeys.quests);
    notifyListeners();
  }
}
