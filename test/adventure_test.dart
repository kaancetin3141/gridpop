import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gridpop/app.dart';
import 'package:gridpop/audio/audio_manager.dart';
import 'package:gridpop/core/constants/app_strings.dart';
import 'package:gridpop/core/constants/storage_keys.dart';
import 'package:gridpop/core/localization_delegates.dart';
import 'package:gridpop/core/theme/app_theme.dart';
import 'package:gridpop/core/utils/seeded_random.dart';
import 'package:gridpop/core/utils/share_text.dart';
import 'package:gridpop/game/adventure/adventure_level.dart';
import 'package:gridpop/game/adventure/adventure_service.dart';
import 'package:gridpop/game/models/board.dart';
import 'package:gridpop/game/models/game_event.dart';
import 'package:gridpop/game/models/game_mode.dart';
import 'package:gridpop/game/models/game_phase.dart';
import 'package:gridpop/game/models/piece_slot.dart';
import 'package:gridpop/game/quests/quest_service.dart';
import 'package:gridpop/game/services/daily_service.dart';
import 'package:gridpop/game/services/game_controller.dart';
import 'package:gridpop/game/services/haptics_service.dart';
import 'package:gridpop/game/services/leaderboard_service.dart';
import 'package:gridpop/screens/adventure/adventure_screen.dart';
import 'package:gridpop/screens/game/game_screen.dart';
import 'package:gridpop/screens/game/widgets/game_over_dialog.dart';
import 'package:gridpop/screens/game/widgets/pause_dialog.dart';
import 'package:gridpop/screens/home/home_screen.dart';
import 'package:gridpop/screens/quests/quests_screen.dart';
import 'package:gridpop/shop/ad_reward_service.dart';
import 'package:gridpop/state/achievements_controller.dart';
import 'package:gridpop/state/app_scope.dart';
import 'package:gridpop/state/inventory_controller.dart';
import 'package:gridpop/state/settings_controller.dart';
import 'package:gridpop/state/stats_controller.dart';
import 'package:gridpop/state/wallet_controller.dart';
import 'package:gridpop/storage/storage_manager.dart';

AppServices services([StorageManager? existing]) {
  final StorageManager storage = existing ?? StorageManager.inMemory();
  final AudioManager audio = AudioManager(backend: SilentAudioBackend());
  final HapticsService haptics = HapticsService(enabled: false);
  return AppServices(
    storage: storage,
    audio: audio,
    haptics: haptics,
    settings:
        SettingsController(storage: storage, audio: audio, haptics: haptics),
    stats: StatsController(storage),
    leaderboard: LeaderboardService(storage),
    daily: DailyService(storage),
    wallet: WalletController(storage),
    inventory: InventoryController(storage),
    ads: const AdRewardService(),
    achievements: AchievementsController(storage),
  );
}

GameController controllerFor(AppServices s) => GameController(
      stats: s.stats,
      leaderboard: s.leaderboard,
      daily: s.daily,
      audio: s.audio,
      haptics: s.haptics,
      wallet: s.wallet,
      adventure: s.adventure,
      quests: s.quests,
    );

/// Rates a board for the gem bot: few gems, and full lines through the rest.
double gemValue(Board board) {
  double value = -40.0 * board.gemCount - board.filledCount * 0.4;
  int filled(bool row, int index) {
    int count = 0;
    for (int i = 0; i < board.size; i++) {
      if (!board.isEmptyAt(row ? index : i, row ? i : index)) {
        count++;
      }
    }
    return count;
  }

  for (int r = 0; r < board.size; r++) {
    for (int c = 0; c < board.size; c++) {
      if (board.hasGemAt(r, c)) {
        final int row = filled(true, r);
        final int col = filled(false, c);
        final int best = row > col ? row : col;
        value += best * best / 4;
      }
    }
  }
  return value;
}

/// Plays the move that looks best for the gems. Returns `false` when stuck.
bool playGemMove(GameController controller) {
  double best = double.negativeInfinity;
  (int slot, int turns, int row, int col)? move;
  for (int i = 0; i < 3; i++) {
    PieceSlot? slot = controller.slotAt(i);
    if (slot == null) {
      continue;
    }
    for (int turn = 0; turn < slot!.shape.uniqueRotations; turn++) {
      for (int r = 0; r < controller.board.size; r++) {
        for (int c = 0; c < controller.board.size; c++) {
          if (!controller.board.canPlace(slot.cells, r, c)) {
            continue;
          }
          final Board preview = controller.board.copy()
            ..place(slot.cells, r, c, 0);
          preview.clearLines(preview.fullRows(), preview.fullColumns());
          final double value = gemValue(preview);
          if (value > best) {
            best = value;
            move = (i, turn, r, c);
          }
        }
      }
      slot = slot.rotated();
    }
  }
  if (move == null) {
    return false;
  }
  for (int i = 0; i < move.$2; i++) {
    controller.rotateSlot(move.$1);
  }
  return controller.placePiece(move.$1, move.$3, move.$4) != null;
}

void playLevel(GameController controller) {
  final AdventureLevel level = controller.level!;
  while (controller.phase == GamePhase.playing && !controller.levelDecided) {
    final bool moved = level.goal == AdventureGoal.gems
        ? playGemMove(controller)
        : controller.playHint() != null;
    if (!moved) {
      return;
    }
    if (!controller.levelDecided) {
      controller.completePlacement();
    }
  }
}

void main() {
  group('gems', () {
    test('a gem needs a block and leaves with it', () {
      final Board board = Board.fromSketch(<String>['##', '#.']);
      board.addGem(1, 1);
      expect(board.gemCount, 0, reason: 'the cell is empty');
      board
        ..addGem(0, 0)
        ..addGem(0, 1)
        ..addGem(1, 0);
      final Board copy = board.copy();
      expect(copy.gemCount, 3);
      board.clearLines(<int>[0], const <int>[]);
      expect(board.gemCount, 1);
      board.setValue(1, 0, Board.empty);
      expect(board.gemCount, 0);
      expect(copy.gemCount, 3, reason: 'copies are independent');
      copy.clear();
      expect(copy.gemCount, 0);
    });
  });

  group('AdventureCatalog', () {
    test('start boards are fair and the same every time', () {
      for (final AdventureLevel level in AdventureCatalog.all) {
        final Board board = Board(AdventureLevel.boardSize);
        final Board again = Board(AdventureLevel.boardSize);
        level.setUp(board);
        level.setUp(again);
        expect(board.toBytes(), again.toBytes());
        expect(board.filledCount, level.blocks, reason: '${level.number}');
        expect(
          board.gemCount,
          level.goal == AdventureGoal.gems ? level.target : 0,
        );
        expect(board.fullRows(), isEmpty);
        expect(board.fullColumns(), isEmpty);
      }
    });

    test('a simple bot can win every level', () async {
      for (final AdventureLevel level in AdventureCatalog.all) {
        int wins = 0;
        for (int seed = 1; seed <= 10; seed++) {
          final AppServices s = services();
          final GameController controller = controllerFor(s);
          await controller.start(
            mode: GameMode.adventure,
            level: level.number,
            random: SeededRandom(seed * 7919),
          );
          playLevel(controller);
          if (controller.levelWon) {
            wins++;
          }
          controller.dispose();
        }
        expect(wins, greaterThanOrEqualTo(3), reason: 'level ${level.number}');
      }
    });
  });

  group('AdventureService', () {
    test('unlocks in order and pays only new stars', () async {
      final StorageManager storage = StorageManager.inMemory();
      final AdventureService service = AdventureService(storage);
      expect(service.isUnlocked(1), isTrue);
      expect(service.isUnlocked(2), isFalse);
      expect(await service.complete(2, 3), 0, reason: 'still locked');
      expect(await service.complete(1, 1), 15);
      expect(await service.complete(1, 1), 0);
      expect(await service.complete(1, 3), 10);
      expect(await service.complete(1, 2), 0);
      expect(service.starsOf(1), 3);
      expect(service.currentLevel, 2);

      final AdventureService restored = AdventureService(storage);
      expect(restored.starsOf(1), 3);
      expect(restored.isUnlocked(2), isTrue);
      await restored.reset();
      expect(AdventureService(storage).completedCount, 0);
    });

    test('damaged progress is repaired instead of trusted', () async {
      final StorageManager storage = StorageManager.inMemory();
      await storage.setString(
        StorageKeys.adventure,
        '{"1":99,"2":"x","3":3,"-4":3,"900":3}',
      );
      final AdventureService service = AdventureService(storage);
      expect(service.starsOf(1), 3);
      expect(service.completedCount, 1);
      await storage.setString(StorageKeys.adventure, '[broken');
      expect(AdventureService(storage).completedCount, 0);
    });
  });

  group('GameController in Adventure', () {
    test('a win stores stars and coins and stays off the leaderboard',
        () async {
      final AppServices s = services();
      final GameController controller = controllerFor(s);
      await controller.start(
        mode: GameMode.adventure,
        level: 1,
        random: SeededRandom(7919),
      );
      playLevel(controller);
      expect(controller.levelWon, isTrue);
      expect(controller.playHint(), isNull, reason: 'the level is decided');
      controller.completePlacement();
      await pumpEventQueue();
      expect(controller.phase, GamePhase.finished);

      final GameEndSummary summary = controller
          .drainEvents()
          .lastWhere((GameEvent e) => e.type == GameEventType.gameOver)
          .payload! as GameEndSummary;
      expect(summary.levelWon, isTrue);
      expect(summary.level, 1);
      expect(s.adventure.starsOf(1), summary.stars);
      expect(s.wallet.coins, 10 + 5 * summary.stars);
      for (final GameMode mode in GameMode.values) {
        expect(s.leaderboard.top(mode), isEmpty);
      }
      expect(s.stats.gamesPlayed, 1);
      controller.dispose();
    });

    test('running out of pieces loses without offering a second chance',
        () async {
      final AppServices s = services();
      final GameController controller = controllerFor(s);
      await controller.start(
        mode: GameMode.adventure,
        level: 40,
        random: SeededRandom(3),
      );
      final int budget = controller.level!.moves;
      while (!controller.levelDecided) {
        // Power-ups keep the board open, so only the budget can end the run.
        controller.clearBoard();
        controller.refreshTray();
        final PieceSlot slot = controller.slotAt(0)!;
        expect(controller.placePiece(0, 0, 0), isNotNull, reason: '$slot');
        if (!controller.levelDecided) {
          controller.completePlacement();
        }
      }
      expect(controller.state.moves, budget);
      controller.completePlacement();
      await pumpEventQueue();
      final List<GameEvent> events = controller.drainEvents();
      expect(
        events.any((GameEvent e) => e.type == GameEventType.reviveOffered),
        isFalse,
      );
      final GameEndSummary summary = events
          .lastWhere((GameEvent e) => e.type == GameEventType.gameOver)
          .payload! as GameEndSummary;
      expect(summary.levelWon, isFalse);
      expect(summary.hasStars, isFalse);
      expect(s.adventure.completedCount, 0);
      expect(s.wallet.coins, 0);
      controller.dispose();
    });

    test('clearing the board frees every gem and wins', () async {
      final AppServices s = services();
      final GameController controller = controllerFor(s);
      await controller.start(mode: GameMode.adventure, level: 3);
      expect(controller.levelProgress, 0);
      expect(controller.clearBoard(), isTrue);
      await pumpEventQueue();
      expect(controller.phase, GamePhase.finished);
      expect(controller.levelWon, isTrue);
      controller.dispose();
    });

    test('restart keeps the level, other modes have none', () async {
      final AppServices s = services();
      final GameController controller = controllerFor(s);
      await controller.start(mode: GameMode.adventure, level: 6);
      await controller.restart();
      expect(controller.level!.number, 6);
      expect(controller.board.gemCount, controller.level!.target);
      await controller.start(mode: GameMode.classic);
      expect(controller.level, isNull);
      expect(controller.levelDecided, isFalse);
      controller.dispose();
    });
  });

  group('QuestService', () {
    const QuestRun bigRun = QuestRun(
      lines: 500,
      pieces: 500,
      score: 50000,
      bestCombo: 9,
      daily: true,
      levelWon: true,
    );

    test('every week has three different, stable quests', () {
      for (int i = 0; i < 60; i++) {
        final String week =
            QuestService.weekKey(DateTime(2026, 12, 28 + i * 7));
        final List<Quest> quests = QuestService.questsFor(week);
        expect(quests, hasLength(QuestService.perWeek));
        expect(
          quests.map((Quest q) => q.metric).toSet(),
          hasLength(QuestService.perWeek),
        );
        expect(QuestService.questsFor(week), quests);
      }
    });

    test('the week starts on Monday, also across a new year', () {
      expect(QuestService.weekKey(DateTime(2026, 12, 28)), '2026-12-28');
      expect(QuestService.weekKey(DateTime(2027, 1, 3, 23)), '2026-12-28');
      expect(QuestService.weekKey(DateTime(2027, 1, 4)), '2027-01-04');
    });

    test('progress, single payout, reload and weekly reset', () async {
      DateTime now = DateTime(2026, 12, 30);
      final StorageManager storage = StorageManager.inMemory();
      final QuestService service = QuestService(storage, now: () => now);
      final Quest quest = service.quests
          .firstWhere((Quest q) => q.metric != QuestMetric.bestCombo);
      expect(await service.claim(quest), 0);
      for (int i = 0; i < 10; i++) {
        await service.record(bigRun);
      }
      expect(service.doneCount, 3);
      final List<int> paid = await Future.wait(<Future<int>>[
        service.claim(quest),
        service.claim(quest),
      ]);
      expect(paid, <int>[quest.reward, 0]);

      final QuestService restored = QuestService(storage, now: () => now);
      expect(restored.isClaimed(quest), isTrue);
      expect(restored.claimableCount, 2);

      now = DateTime(2027, 1, 4);
      expect(restored.doneCount, 0);
      expect(QuestService(storage, now: () => now).doneCount, 0);
    });

    test('damaged storage starts from zero', () async {
      final StorageManager storage = StorageManager.inMemory();
      final String week = QuestService.weekKey(DateTime.now());
      final Quest quest = QuestService.questsFor(week).first;
      await storage.setString(
        StorageKeys.quests,
        '{"week":"$week","progress":{"${quest.id}":-5},"claimed":"x"}',
      );
      final QuestService service = QuestService(storage);
      expect(service.progressOf(quest), 0);
      expect(service.isClaimed(quest), isFalse);
    });

    test('a finished run counts, the daily only once per day', () async {
      final AppServices s = services();
      final GameController controller = controllerFor(s);
      int dailies = 0;
      for (int i = 0; i < 2; i++) {
        final bool before = s.daily.isCompletedToday;
        await controller.start(mode: GameMode.daily);
        controller.playHint();
        await controller.finish();
        if (!before && s.daily.isCompletedToday) {
          dailies++;
        }
      }
      expect(dailies, 1);
      for (final Quest quest in s.quests.quests) {
        if (quest.metric == QuestMetric.dailies) {
          expect(s.quests.progressOf(quest), 1);
        }
        if (quest.metric == QuestMetric.games) {
          expect(s.quests.progressOf(quest), 2);
        }
      }
      controller.dispose();
    });
  });

  test('both languages have every new text', () {
    final AppStrings en = AppStrings.ofLanguage('en');
    final AppStrings tr = AppStrings.ofLanguage('tr');
    final List<String> keys = <String>[
      GameMode.adventure.labelKey,
      GameMode.adventure.descriptionKey,
      for (final AdventureGoal goal in AdventureGoal.values) goal.labelKey,
      for (final Quest quest in QuestService.pool) quest.labelKey,
      'quests.title',
      'quests.claim',
      'adventure.next',
      'share.button',
    ];
    for (final String key in keys) {
      expect(en.t(key), isNot(key));
      expect(tr.t(key), isNot(key));
      expect(tr.t(key), isNot(en.t(key)), reason: '$key is not translated');
    }
  });

  test('the shared text holds the result', () {
    const GameEndSummary summary = GameEndSummary(
      mode: GameMode.adventure,
      score: 1234,
      previousBest: 0,
      isNewRecord: false,
      stars: 2,
      moves: 10,
      linesCleared: 7,
      bestCombo: 3,
      playSeconds: 60,
      level: 5,
      levelWon: true,
    );
    final String text = ShareText.forRun(
      AppStrings.ofLanguage('tr'),
      summary,
      date: DateTime(2026, 12, 28),
    );
    expect(text, contains('Bölüm 5'));
    expect(text, contains('★★☆'));
    expect(text, contains('x3'));
  });

  for (final String language in AppStrings.supportedLanguageCodes) {
    testWidgets('dialogs open in $language', (WidgetTester tester) async {
      final AppServices s = services();
      s.settings.setLanguageCode(language);
      await tester.pumpWidget(GridPopApp(services: s));
      await tester.pump(const Duration(seconds: 1));
      showPauseDialog(
        tester.element(find.byType(HomeScreen)),
        score: 1,
        seconds: 1,
        combo: 1,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(Dialog), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  group('screens', () {
    Widget app(AppServices s, Widget home, {String language = 'tr'}) =>
        AppScope(
          services: s,
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: Locale(language),
            supportedLocales: const <Locale>[Locale('en'), Locale('tr')],
            localizationsDelegates: appLocalizationsDelegates,
            home: home,
          ),
        );

    for (final Size size in const <Size>[
      Size(320, 568),
      Size(640, 360),
      Size(1280, 800),
    ]) {
      testWidgets('fit on ${size.width.toInt()}x${size.height.toInt()}',
          (WidgetTester tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final Widget screen in const <Widget>[
          HomeScreen(),
          AdventureScreen(),
          QuestsScreen(),
          GameScreen(mode: GameMode.adventure, level: 39),
        ]) {
          await tester.pumpWidget(app(services(), screen));
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull, reason: '$screen');
          await tester.pumpWidget(const SizedBox());
        }
      });
    }

    testWidgets('locked levels do not open, open ones do',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(services(), const AdventureScreen()));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('2'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(GameScreen), findsNothing);
      await tester.tap(find.text('1'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(GameScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a won level leads to the next one',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final AppServices s = services();
      await s.adventure.complete(1, 1);
      await s.adventure.complete(2, 1);
      final GameController controller = controllerFor(s);
      await tester.pumpWidget(
        app(
          s,
          GameScreen(
            mode: GameMode.adventure,
            level: 3,
            controller: controller,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      controller.clearBoard();
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(find.text('Bölüm tamamlandı!'), findsOneWidget);
      await tester.ensureVisible(find.text('Sonraki bölüm'));
      await tester.tap(find.text('Sonraki bölüm'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(controller.level!.number, 4);
      expect(controller.phase, GamePhase.playing);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    testWidgets('the result is copied and the button says so',
        (WidgetTester tester) async {
      String? copied;
      bool refuse = true;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            if (refuse) {
              throw PlatformException(code: 'denied');
            }
            copied = (call.arguments as Map<Object?, Object?>)['text']
                as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        app(
          services(),
          Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => showGameOverDialog(
                context,
                summary: const GameEndSummary(
                  mode: GameMode.classic,
                  score: 900,
                  previousBest: 1000,
                  isNewRecord: false,
                  stars: 0,
                  moves: 5,
                  linesCleared: 2,
                  bestCombo: 1,
                  playSeconds: 9,
                ),
                onRetry: () async {},
                onMenu: () async {},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Sonraki bölüm'), findsNothing);
      await tester.ensureVisible(find.text('Sonucu kopyala'));
      await tester.tap(find.text('Sonucu kopyala'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Kopyalanamadı'), findsOneWidget);
      refuse = false;
      await tester.tap(find.text('Kopyalanamadı'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Kopyalandı'), findsOneWidget);
      expect(copied, contains('GridPop'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('claiming a quest pays the wallet once',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final AppServices s = services();
      for (int i = 0; i < 10; i++) {
        await s.quests.record(
          const QuestRun(
            lines: 500,
            pieces: 500,
            score: 50000,
            bestCombo: 9,
            daily: true,
            levelWon: true,
          ),
        );
      }
      await tester.pumpWidget(app(s, const QuestsScreen()));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Ödülü al'), findsNWidgets(3));
      await tester.tap(find.text('Ödülü al').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(s.wallet.coins, s.quests.quests.first.reward);
      expect(find.text('Ödülü al'), findsNWidgets(2));
      expect(find.text('Ödül alındı'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
