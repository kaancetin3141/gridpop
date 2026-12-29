import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/storage_keys.dart';
import '../../core/utils/safe_numbers.dart';
import '../../storage/storage_manager.dart';
import 'adventure_level.dart';

/// Owns the Adventure progress: best stars per level and what is unlocked.
class AdventureService extends ChangeNotifier {
  AdventureService(this._storage) {
    _load();
  }

  final StorageManager _storage;

  /// Level number -> best star count (1-3). Unfinished levels are absent.
  final Map<int, int> _stars = <int, int>{};

  int starsOf(int level) => _stars[level] ?? 0;

  bool isCompleted(int level) => _stars.containsKey(level);

  /// Level 1 is always open; every other level opens with the one before it.
  bool isUnlocked(int level) => level == 1 || isCompleted(level - 1);

  int get completedCount => _stars.length;

  int get totalStars =>
      _stars.values.fold<int>(0, (int sum, int stars) => sum + stars);

  /// The first level that is not finished yet, or the last one.
  int get currentLevel {
    for (int i = 1; i <= AdventureCatalog.count; i++) {
      if (!isCompleted(i)) {
        return i;
      }
    }
    return AdventureCatalog.count;
  }

  /// Stores a win and returns the coins it pays.
  ///
  /// Only stars that were not earned before pay out, so replaying an easy level
  /// cannot be used to farm coins.
  Future<int> complete(int level, int stars) async {
    if (AdventureCatalog.byNumber(level) == null || !isUnlocked(level)) {
      return 0;
    }
    final int earned = stars.clamp(1, 3);
    final int before = starsOf(level);
    if (earned <= before) {
      return 0;
    }
    final int coins = (before == 0 ? CoinConfig.adventureBase : 0) +
        (earned - before) * CoinConfig.adventurePerStar;
    _stars[level] = earned;
    notifyListeners();
    await _persist();
    return coins;
  }

  void _load() {
    final Map<String, dynamic>? raw = _storage.getMap(StorageKeys.adventure);
    if (raw == null) {
      return;
    }
    // Storage is untrusted. Reading in level order also drops wins behind a
    // locked level, so a damaged payload cannot leave holes in the path.
    for (int i = 1; i <= AdventureCatalog.count; i++) {
      final int stars = jsonInt(raw['$i']) ?? 0;
      if (stars < 1) {
        break;
      }
      _stars[i] = stars > 3 ? 3 : stars;
    }
  }

  Future<void> _persist() => _storage.setMap(
        StorageKeys.adventure,
        <String, dynamic>{
          for (final MapEntry<int, int> entry in _stars.entries)
            '${entry.key}': entry.value,
        },
      );

  Future<void> reset() async {
    _stars.clear();
    await _storage.remove(StorageKeys.adventure);
    notifyListeners();
  }
}
