import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gridpop/core/constants/app_strings.dart';
import 'package:gridpop/core/constants/storage_keys.dart';
import 'package:gridpop/core/localization_delegates.dart';
import 'package:gridpop/core/theme/app_theme.dart';
import 'package:gridpop/core/utils/seeded_random.dart';
import 'package:gridpop/game/events/event_service.dart';
import 'package:gridpop/game/models/game_mode.dart';
import 'package:gridpop/game/quests/quest_service.dart';
import 'package:gridpop/game/services/game_controller.dart';
import 'package:gridpop/screens/event/event_screen.dart';
import 'package:gridpop/screens/shop/shop_screen.dart';
import 'package:gridpop/shop/shop_item.dart';
import 'package:gridpop/state/app_scope.dart';
import 'package:gridpop/storage/storage_manager.dart';

import 'adventure_test.dart' show controllerFor, playLevel;
import 'widget_test.dart' show buildServices;

const QuestRun _run = QuestRun(
  lines: 10,
  pieces: 40,
  score: 900,
  bestCombo: 3,
  daily: true,
  levelWon: true,
);

void main() {
  group('EventService', () {
    test('one source pays double and it changes every week', () {
      EventSource? last;
      final Set<EventSource> seen = <EventSource>{};
      for (int i = 0; i < 8; i++) {
        final EventSource now = EventService.doubledFor(
          QuestService.weekKey(DateTime(2026, 12, 28 + i * 7)),
        );
        expect(now, isNot(last));
        seen.add(now);
        last = now;
      }
      expect(seen, EventSource.values.toSet());
    });

    test('a run pays its stars, survives a restart, ends with the week',
        () async {
      final StorageManager storage = StorageManager.inMemory();
      DateTime now = DateTime(2026, 12, 29);
      final EventService event = EventService(storage, now: () => now);
      await event.record(_run);
      final int doubled = event.doubled.points * event.doubled.countIn(_run);
      expect(event.points, 10 + 6 + 6 + 10 + doubled);
      expect(await event.claim(EventService.tiers.first), isTrue);
      expect(await event.claim(EventService.tiers.first), isFalse);
      expect(await event.claim(EventService.tiers.last), isFalse);

      final EventService again = EventService(storage, now: () => now);
      expect(again.points, event.points);
      expect(again.isClaimed(EventService.tiers.first), isTrue);

      now = DateTime(2027, 1, 4);
      expect(again.points, 0);
      expect(again.isClaimed(EventService.tiers.first), isFalse);
      expect(EventService(storage, now: () => now).points, 0);
    });

    test('a damaged save is repaired', () async {
      final StorageManager storage = StorageManager.inMemory();
      await storage.setMap(StorageKeys.event, <String, dynamic>{
        'week': QuestService.weekKey(DateTime.now()),
        'points': -5,
        'claimed': 'x',
      });
      expect(EventService(storage).points, 0);
    });

    test('a finished run counts', () async {
      final AppServices s = buildServices();
      final GameController controller = controllerFor(s);
      await controller.start(
        mode: GameMode.adventure,
        level: 1,
        random: SeededRandom(7919),
      );
      playLevel(controller);
      controller.completePlacement();
      await pumpEventQueue();
      expect(s.event.points, greaterThan(0));
      controller.dispose();
    });
  });

  test('every event text exists in both languages', () {
    final List<String> keys = <String>[
      for (final EventSource source in EventSource.values) source.labelKey,
      for (final BlockSkin skin in BlockSkin.values) skin.nameKey,
      'event.title', 'event.hint', 'event.stars', 'event.how', 'event.double',
      'event.skinReward', 'event.claim', 'event.locked', 'event.short',
    ];
    for (final String code in <String>['en', 'tr']) {
      for (final String key in keys) {
        expect(AppStrings.ofLanguage(code).t(key), isNot(key), reason: '$code $key');
      }
    }
  });

  Widget app(AppServices s, Widget home) => AppScope(
        services: s,
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('tr'),
          supportedLocales: const <Locale>[Locale('en'), Locale('tr')],
          localizationsDelegates: appLocalizationsDelegates,
          home: home,
        ),
      );

  testWidgets('the last step gives the skin, then coins once it is owned',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final AppServices s = buildServices();
    for (int i = 0; i < 9; i++) {
      await s.event.record(_run);
    }
    await tester.pumpWidget(app(s, const EventScreen()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Al'), findsNWidgets(5));
    await tester.tap(find.text('Al').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.inventory.ownsSkin(BlockSkin.galaxy), isTrue);
    expect(s.inventory.skin.value, BlockSkin.galaxy);
    expect(s.wallet.coins, 0);
    await tester.tap(find.text('Al').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.wallet.coins, EventService.tiers.first.coins);

    await s.event.reset();
    for (int i = 0; i < 9; i++) {
      await s.event.record(_run);
    }
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Al').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.wallet.coins, 20 + EventService.tiers.last.coins);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the shop sends event blocks to the event, not to the till',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(460, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final AppServices s = buildServices();
    await s.wallet.add(5000);
    await tester.pumpWidget(app(s, const ShopScreen()));
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('Etkinlik'));
    await tester.tap(find.text('Etkinlik'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EventScreen), findsOneWidget);
    expect(s.wallet.coins, 5000);
    expect(s.inventory.ownsSkin(BlockSkin.galaxy), isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}
