// Pacing check with a headless greedy bot (CLAUDE.md 11, M9). Prints a milestone log
// for tuning balance.dart.

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/sim/bot.dart';

double _at(GreedyBot bot, String label) =>
    bot.milestones.firstWhere((m) => m.label == label, orElse: () => fail('never reached "$label"')).seconds / 3600;

void _log(String title, GreedyBot bot) {
  // ignore: avoid_print
  print('--- $title ---\n${bot.milestones.join('\n')}\n'
      'upgrades bought: ${bot.bought}, longest wait between buys: ${(bot.longestStall / 60).toStringAsFixed(0)} min');
}

void main() {
  test('active play: 5nm socket in 30-60 min, 3nm socket in 4-8 h, no long stalls', () {
    final bot = GreedyBot(GameState.newGame());
    bot.run(untilSeconds: 4 * 86400, stopAtChip: 3);
    _log('active', bot);

    expect(_at(bot, 'build 5NM'), inInclusiveRange(0.5, 1.0));
    expect(_at(bot, 'build 3NM'), inInclusiveRange(4, 8));
    expect(bot.longestStall, lessThan(2 * 3600), reason: 'stuck >2h without buying');
    // No runaway: cash never piles up beyond a few hours of income.
    expect(bot.s.cash, lessThan(bot.incomePerMin() * 60 * 3));
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('casual play (incl. offline nights): 2nm ready in 2-4 days', () {
    final bot = GreedyBot(GameState.newGame());
    // First 2h session, then 10 minutes every hour 08:00-24:00, asleep 00:00-08:00.
    bool active(double t) {
      if (t < 7200) return true;
      final h = (t / 3600) % 24;
      return h >= 8 && (t % 3600) < 600;
    }

    bot.run(untilSeconds: 6 * 86400, stopAtChip: 3, active: active);
    _log('casual', bot);

    expect(_at(bot, '2NM ready'), inInclusiveRange(48, 96));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
