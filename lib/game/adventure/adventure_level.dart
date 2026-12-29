import '../../core/utils/seeded_random.dart';
import '../models/board.dart';

/// What the player has to do to finish an Adventure level.
enum AdventureGoal {
  /// Clear a number of rows and columns.
  lines('adventure.goalLines'),

  /// Reach a score.
  score('adventure.goalScore'),

  /// Free every gem frozen into the board by clearing its cell.
  gems('adventure.goalGems');

  const AdventureGoal(this.labelKey);

  final String labelKey;
}

/// One hand-paced Adventure level: a goal, a piece budget and a start board.
///
/// Levels are pure data. The start board is generated from the level number, so
/// every device sees the same layout and nothing has to be shipped as an asset.
class AdventureLevel {
  const AdventureLevel({
    required this.number,
    required this.goal,
    required this.target,
    required this.moves,
    required this.blocks,
  });

  /// 1-based level number.
  final int number;
  final AdventureGoal goal;

  /// Lines, points or gems, depending on [goal].
  final int target;

  /// How many pieces may be placed.
  final int moves;

  /// Blocks already on the board when the level starts.
  final int blocks;

  static const int boardSize = 8;

  /// Fills [board] with the start layout of this level.
  void setUp(Board board) {
    final SeededRandom random =
        SeededRandom.fromString('gridpop-adventure-$number');
    final int size = board.size;
    final List<int> cells = List<int>.generate(size * size, (int i) => i);
    random.shuffle(cells);

    // A line that starts almost full would hand out the first clear for free,
    // so no row or column may hold more than half a line of blocks.
    final List<int> perRow = List<int>.filled(size, 0);
    final List<int> perCol = List<int>.filled(size, 0);
    final int maxPerLine = size ~/ 2;
    int placed = 0;
    int gems = 0;
    for (final int cell in cells) {
      if (placed >= blocks) {
        break;
      }
      final int row = cell ~/ size;
      final int col = cell % size;
      if (perRow[row] >= maxPerLine || perCol[col] >= maxPerLine) {
        continue;
      }
      perRow[row]++;
      perCol[col]++;
      placed++;
      board.setValue(row, col, 1 + random.nextInt(8));
      if (goal == AdventureGoal.gems && gems < target) {
        board.addGem(row, col);
        gems++;
      }
    }
  }

  /// Stars for a won level: the more pieces are left, the more stars.
  int starsFor(int movesLeft) {
    if (movesLeft * 100 >= moves * 30) {
      return 3;
    }
    if (movesLeft * 100 >= moves * 12) {
      return 2;
    }
    return 1;
  }
}

/// The shipped Adventure levels, easiest first.
class AdventureCatalog {
  const AdventureCatalog._();

  static const int count = 80;

  static final List<AdventureLevel> all =
      List<AdventureLevel>.unmodifiable(<AdventureLevel>[
    for (int i = 1; i <= count; i++) _build(i),
  ]);

  /// Level [number], or `null` when it does not exist.
  static AdventureLevel? byNumber(int number) =>
      number < 1 || number > count ? null : all[number - 1];

  static AdventureLevel _build(int n) => n <= 40 ? _first(n) : _second(n);

  /// Levels 41 to 80: not longer than the first forty but tighter, with fuller
  /// boards and fewer spare pieces.
  static AdventureLevel _second(int n) {
    final int step = (n - 41) ~/ 3; // 0 to 13
    switch (n % 3) {
      case 1:
        final int lines = 9 + step;
        return AdventureLevel(
          number: n,
          goal: AdventureGoal.lines,
          target: lines,
          moves: lines * 5 ~/ 2 + 5,
          blocks: 14 + step ~/ 2,
        );
      case 2:
        final int score = 320 + step * 25;
        return AdventureLevel(
          number: n,
          goal: AdventureGoal.score,
          target: score,
          moves: 29 + step * 3 ~/ 2,
          blocks: 14 + step ~/ 2,
        );
      default:
        final int gems = 9 + step ~/ 2;
        return AdventureLevel(
          number: n,
          goal: AdventureGoal.gems,
          target: gems,
          moves: 6 + gems * 2,
          blocks: gems + 7,
        );
    }
  }

  static AdventureLevel _first(int n) {
    // The goals rotate so two levels in a row never ask for the same thing.
    switch (n % 3) {
      case 1:
        final int lines = 3 + n ~/ 3;
        return AdventureLevel(
          number: n,
          goal: AdventureGoal.lines,
          target: lines,
          moves: lines * 3 + 9,
          blocks: (n ~/ 3).clamp(0, 14),
        );
      case 2:
        final int score = 150 + (n ~/ 3) * 25;
        return AdventureLevel(
          number: n,
          goal: AdventureGoal.score,
          target: score,
          moves: 16 + (n ~/ 3) * 2,
          blocks: (n ~/ 3).clamp(0, 14),
        );
      default:
        final int gems = (2 + n ~/ 4).clamp(3, 12);
        return AdventureLevel(
          number: n,
          goal: AdventureGoal.gems,
          target: gems,
          moves: 9 + gems * 2,
          blocks: gems + 3 + n ~/ 8,
        );
    }
  }
}
