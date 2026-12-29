import 'package:flutter/foundation.dart';

import '../core/constants/storage_keys.dart';
import '../shop/shop_item.dart';
import '../storage/storage_manager.dart';

/// Consumable power-ups bought in the shop and spent during a run.
///
/// Counts are persisted as `{ itemId: count }` so the stock survives app
/// restarts.
class InventoryController extends ChangeNotifier {
  InventoryController(this._storage) {
    _load();
  }

  final StorageManager _storage;

  final Map<String, int> _counts = <String, int>{};

  final Set<BlockSkin> _skins = <BlockSkin>{};

  /// The skin worn right now; null means the visual style's own blocks.
  ///
  /// A separate notifier, so spending a power-up mid run does not rebuild the
  /// whole app theme.
  final ValueNotifier<BlockSkin?> skin = ValueNotifier<BlockSkin?>(null);

  bool ownsSkin(BlockSkin item) => _skins.contains(item);

  int countOf(ShopItemId item) => _counts[item.storageKey] ?? 0;

  int get totalItems {
    int total = 0;
    for (final int count in _counts.values) {
      total += count;
    }
    return total;
  }

  void _load() {
    final Map<String, dynamic>? skins = _storage.getMap(StorageKeys.skins);
    final Object? owned = skins?['owned'];
    if (owned is List) {
      _skins.addAll(owned.map(BlockSkin.fromStorage).whereType<BlockSkin>());
    }
    final BlockSkin? worn = BlockSkin.fromStorage(skins?['worn']);
    skin.value = _skins.contains(worn) ? worn : null;

    final Map<String, dynamic>? stored = _storage.getMap(StorageKeys.inventory);
    if (stored == null) {
      return;
    }
    for (final ShopItem item in ShopCatalog.all) {
      final Object? raw = stored[item.id.storageKey];
      if (raw is int && raw > 0) {
        _counts[item.id.storageKey] = raw;
      }
    }
  }

  /// Adds one [item] to the stock (called after a successful purchase).
  Future<void> add(ShopItemId item) async {
    final String key = item.storageKey;
    _counts[key] = countOf(item) + 1;
    await _persist();
    notifyListeners();
  }

  /// Unlocks [item] for good and puts it on.
  Future<void> addSkin(BlockSkin item) async {
    _skins.add(item);
    await wearSkin(item);
  }

  /// Wears an owned skin; null goes back to the visual style's blocks.
  Future<void> wearSkin(BlockSkin? item) async {
    if (item != null && !_skins.contains(item)) {
      return;
    }
    skin.value = item;
    notifyListeners();
    await _storage.setMap(StorageKeys.skins, <String, dynamic>{
      'owned': <String>[for (final BlockSkin s in _skins) s.name],
      'worn': item?.name,
    });
  }

  /// Consumes one [item]. Returns `false` when the stock is empty.
  Future<bool> consume(ShopItemId item) async {
    final int count = countOf(item);
    if (count <= 0) {
      return false;
    }
    final String key = item.storageKey;
    if (count == 1) {
      _counts.remove(key);
    } else {
      _counts[key] = count - 1;
    }
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> _persist() async {
    await _storage.setMap(
      StorageKeys.inventory,
      <String, dynamic>{
        for (final MapEntry<String, int> entry in _counts.entries)
          entry.key: entry.value,
      },
    );
  }

  @override
  void dispose() {
    skin.dispose();
    super.dispose();
  }

  Future<void> reset() async {
    _counts.clear();
    _skins.clear();
    skin.value = null;
    await _storage.remove(StorageKeys.skins);
    await _storage.remove(StorageKeys.inventory);
    notifyListeners();
  }
}
