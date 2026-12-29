import '../core/constants/app_constants.dart';
import '../core/theme/visual_style.dart';

/// Power-ups sold in the shop.
enum ShopItemId {
  /// Replaces the tray with a fresh, playable batch.
  refreshTray,

  /// Blasts every block off the board.
  clearBoard,

  /// Starts a 15 second double point surge.
  booster,

  /// Removes a single block the player taps (airdrop style).
  hammer,

  /// Blows a 3x3 hole around the tapped block.
  bomb;

  /// Stable key used for persistence and localization.
  String get storageKey => name;
}

/// One purchasable power-up.
class ShopItem {
  const ShopItem({
    required this.id,
    required this.price,
  });

  final ShopItemId id;
  final int price;

  String get nameKey => 'shopItem.${id.storageKey}.name';

  String get descriptionKey => 'shopItem.${id.storageKey}.desc';
}

/// The whole shop catalogue.
class ShopCatalog {
  const ShopCatalog._();

  static const List<ShopItem> all = <ShopItem>[
    ShopItem(
      id: ShopItemId.refreshTray,
      price: ShopConfig.refreshTrayPrice,
    ),
    ShopItem(
      id: ShopItemId.clearBoard,
      price: ShopConfig.clearBoardPrice,
    ),
    ShopItem(
      id: ShopItemId.booster,
      price: ShopConfig.boosterPrice,
    ),
    ShopItem(
      id: ShopItemId.hammer,
      price: ShopConfig.hammerPrice,
    ),
    ShopItem(
      id: ShopItemId.bomb,
      price: ShopConfig.bombPrice,
    ),
  ];

  static ShopItem byId(ShopItemId id) =>
      all.firstWhere((ShopItem item) => item.id == id);
}

/// Block skins: a one time purchase that changes how blocks look, never how
/// the game plays.
enum BlockSkin {
  wood(BlockStyle.wood, ShopConfig.woodSkinPrice),
  ice(BlockStyle.ice, ShopConfig.iceSkinPrice),
  gem(BlockStyle.gem, ShopConfig.gemSkinPrice),

  /// Last reward of the weekly event, never for sale.
  galaxy(BlockStyle.galaxy, null);

  const BlockSkin(this.block, this.price);

  final BlockStyle block;
  /// Coins, or `null` for a skin that can only be won.
  final int? price;

  String get nameKey => 'skin.$name';

  static BlockSkin? fromStorage(Object? raw) {
    for (final BlockSkin skin in values) {
      if (skin.name == raw) {
        return skin;
      }
    }
    return null;
  }
}
