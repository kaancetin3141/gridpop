import 'package:flutter/foundation.dart';

import '../../core/constants/storage_keys.dart';
import '../../core/utils/safe_numbers.dart';
import '../../shop/shop_item.dart';
import '../../storage/storage_manager.dart';
import '../quests/quest_service.dart';

/// Where event stars come from. One source pays double each week.
enum EventSource {
  lines(1),
  combos(2),
  levels(6),
  dailies(10);

  const EventSource(this.points);

  /// Stars per line, combo step, won level or finished Daily Challenge.
  final int points;

  String get labelKey => 'event.$name';

  int countIn(QuestRun run) => switch (this) {
        EventSource.lines => run.lines,
        EventSource.combos => run.bestCombo,
        EventSource.levels => run.levelWon ? 1 : 0,
        EventSource.dailies => run.daily ? 1 : 0,
      };
}

/// One step of the reward road.
class EventTier {
  const EventTier(this.points, this.coins, [this.skin]);

  /// Stars needed.
  final int points;

  /// Coins paid; for a [skin] tier only when the skin is already owned.
  final int coins;
  final BlockSkin? skin;
}

/// The weekly event: collect stars in any mode, climb five reward steps.
///
/// It starts over every Monday, like the quests, and needs no server.
class EventService extends ChangeNotifier {
  EventService(this._storage, {DateTime Function() now = DateTime.now})
      : _now = now {
    _load();
  }

  static const List<EventTier> tiers = <EventTier>[
    EventTier(20, 20),
    EventTier(50, 30),
    EventTier(90, 45),
    EventTier(140, 60),
    EventTier(200, 150, BlockSkin.galaxy),
  ];

  final StorageManager _storage;
  final DateTime Function() _now;

  String _week = '';
  int _points = 0;
  final Set<int> _claimed = <int>{};

  /// The source that pays double in the week starting at [week]. It rotates,
  /// so two weeks in a row are never the same.
  static EventSource doubledFor(String week) {
    final DateTime monday = DateTime.parse(week);
    final int weeks = DateTime.utc(monday.year, monday.month, monday.day)
            .millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay ~/
        7;
    return EventSource.values[weeks % EventSource.values.length];
  }

  EventSource get doubled {
    _roll();
    return doubledFor(_week);
  }

  int get points {
    _roll();
    return _points;
  }

  int pointsPer(EventSource source) =>
      source.points * (source == doubled ? 2 : 1);

  bool isClaimed(EventTier tier) {
    _roll();
    return _claimed.contains(tier.points);
  }

  bool canClaim(EventTier tier) => points >= tier.points && !isClaimed(tier);

  int get claimableCount => tiers.where(canClaim).length;

  /// The step being worked on, or `null` when the road is finished.
  EventTier? get next {
    for (final EventTier tier in tiers) {
      if (points < tier.points) {
        return tier;
      }
    }
    return null;
  }

  /// Days until the next event, at least one.
  int get daysLeft => 8 - _now().weekday;

  /// Adds the stars of a finished run.
  Future<void> record(QuestRun run) async {
    _roll();
    for (final EventSource source in EventSource.values) {
      _points += source.countIn(run) * pointsPer(source);
    }
    notifyListeners();
    await _persist();
  }

  /// Marks [tier] as collected. Returns `false` when it cannot be collected.
  Future<bool> claim(EventTier tier) async {
    if (!canClaim(tier)) {
      return false;
    }
    // Marked before the write, so a double tap can never pay twice.
    _claimed.add(tier.points);
    notifyListeners();
    await _persist();
    return true;
  }

  void _roll() {
    final String week = QuestService.weekKey(_now());
    if (week == _week) {
      return;
    }
    _week = week;
    _points = 0;
    _claimed.clear();
  }

  void _load() {
    _roll();
    final Map<String, dynamic>? raw = _storage.getMap(StorageKeys.event);
    if (raw == null || raw['week'] != _week) {
      return;
    }
    final int stored = jsonInt(raw['points']) ?? 0;
    _points = stored < 0 ? 0 : stored;
    final Object? claimed = raw['claimed'];
    if (claimed is List) {
      for (final EventTier tier in tiers) {
        if (claimed.contains(tier.points)) {
          _claimed.add(tier.points);
        }
      }
    }
  }

  Future<void> _persist() => _storage.setMap(
        StorageKeys.event,
        <String, dynamic>{
          'week': _week,
          'points': _points,
          'claimed': _claimed.toList(growable: false),
        },
      );

  Future<void> reset() async {
    _points = 0;
    _claimed.clear();
    await _storage.remove(StorageKeys.event);
    notifyListeners();
  }
}
