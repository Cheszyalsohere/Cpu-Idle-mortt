// Pacing check with a headless greedy bot (CLAUDE.md 11, M9). Prints a milestone log
// for tuning balance.dart.

import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/economy/prestige.dart';
import 'package:silicon_rise/core/models/game_state.dart';
import 'package:silicon_rise/core/models/prestige.dart';
import 'package:silicon_rise/core/sim/bot.dart';

double _at(GreedyBot bot, String label) =>
    bot.milestones.firstWhere((m) => m.label == label, orElse: () => fail('never reached "$label"')).seconds / 3600;

void _log(String title, GreedyBot bot) {
  // ignore: avoid_print
  print('--- $title ---\n${bot.milestones.join('\n')}\n'
      'upgrades bought: ${bot.bought}, longest wait between buys: ${(bot.longestStall / 60).toStringAsFixed(0)} min');
}

void main() {
  test('active play (fast on purpose): 5nm socket in 6-60 min, 3nm in 0.5-8 h, no long stalls', () {
    final bot = GreedyBot(GameState.newGame());
    bot.run(untilSeconds: 4 * 86400, stopAtChip: 3);
    _log('active', bot);

    expect(_at(bot, 'build 5NM'), inInclusiveRange(0.1, 1.0));
    expect(_at(bot, 'build 3NM'), inInclusiveRange(0.5, 8));
    expect(bot.longestStall, lessThan(2 * 3600), reason: 'stuck >2h without buying');
    // No runaway: cash never piles up beyond a few hours of income.
    expect(bot.s.cash, lessThan(bot.incomePerMin() * 60 * 3));
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('casual play (incl. offline nights): 2nm ready in 0.5-4 days', () {
    final bot = GreedyBot(GameState.newGame());
    // First 2h session, then 10 minutes every hour 08:00-24:00, asleep 00:00-08:00.
    bool active(double t) {
      if (t < 7200) return true;
      final h = (t / 3600) % 24;
      return h >= 8 && (t % 3600) < 600;
    }

    bot.run(untilSeconds: 6 * 86400, stopAtChip: 3, active: active);
    _log('casual', bot);

    expect(_at(bot, '2NM ready'), inInclusiveRange(12, 96));
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('casual play: GPU Board 2-11 days, Server Rack 3-17, Data Hall 5-34', () {
    final bot = GreedyBot(GameState.newGame());
    bool active(double t) {
      if (t < 7200) return true;
      final h = (t / 3600) % 24;
      return h >= 8 && (t % 3600) < 600;
    }

    bot.run(untilSeconds: 14 * 86400, stopAtChip: 4, active: active);
    _log('casual to GPU', bot);
    final ready = _at(bot, 'GPU ready');
    expect(ready, inInclusiveRange(2 * 24, 11 * 24));
    final before = bot.milestones.firstWhere((m) => m.label == 'build GPU').incomePerMin;
    bot.run(untilSeconds: bot.t + 2 * 86400, active: active);
    expect(bot.incomePerMin(), greaterThan(before * 2), reason: 'the GPU Board should matter');

    // M14b: Server Rack about two weeks in, and it keeps growing once built.
    bot.run(untilSeconds: 20 * 86400, stopAtChip: 5, active: active);
    _log('casual to RACK', bot);
    expect(_at(bot, 'RACK ready'), inInclusiveRange(3 * 24, 17 * 24));
    final atRack = bot.incomePerMin();
    bot.run(untilSeconds: bot.t + 4 * 86400, active: active);
    expect(bot.s.chips[5].clusters.length, greaterThanOrEqualTo(2), reason: 'the bot buys servers');
    expect(bot.incomePerMin(), greaterThan(atRack * 2));

    // M14c: Data Hall about a month in; it earns and its power follows day and night.
    bot.run(untilSeconds: 40 * 86400, stopAtChip: 6, active: active);
    _log('casual to HALL', bot);
    expect(_at(bot, 'HALL ready'), inInclusiveRange(5 * 24, 34 * 24));
    final atHall = bot.incomePerMin();
    bot.run(untilSeconds: bot.t + 3 * 86400, active: active);
    expect(bot.s.chips[6].clusters.first.cores, greaterThan(2), reason: 'the bot fills the hall');
    expect(bot.incomePerMin(), greaterThan(atHall * 2));
  }, timeout: const Timeout(Duration(minutes: 40)));

  test('model release: run 2 reaches 5nm in < 1 h and 3nm in < 1 day', () {
    final s = GameState.newGame();
    final run1 = GreedyBot(s);
    run1.run(untilSeconds: 6 * 86400, stopWhen: Prestige.canRelease);
    expect(Prestige.canRelease(s), isTrue, reason: 'run 1 never reached the release');
    final gain = Prestige.release(s);
    // Spend P: auto-upgrade and head start first, then the rest by priority while affordable.
    const order = [
      PrestigeId.seedFunding,
      PrestigeId.modelScale,
      PrestigeId.jobBoost,
      PrestigeId.fastFab,
      PrestigeId.headStart,
      PrestigeId.autoTuner,
      PrestigeId.longContext,
    ];
    var bought = true;
    while (bought) {
      bought = false;
      for (final id in order) {
        if (Prestige.buy(s, id)) bought = true;
      }
    }
    // ignore: avoid_print
    print('--- release v1 at ${(run1.t / 3600).toStringAsFixed(1)} h, +${gain.toStringAsFixed(0)} P, '
        'levels ${s.prestige.levels}');

    final run2 = GreedyBot(s);
    run2.run(untilSeconds: 2 * 86400, stopAtChip: 2);
    _log('run 2', run2);
    expect(_at(run2, 'build 5NM'), lessThan(1));
    expect(_at(run2, '3NM ready'), lessThan(24));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
