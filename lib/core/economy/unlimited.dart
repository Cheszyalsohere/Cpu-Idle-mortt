import '../balance.dart';
import '../models/game_state.dart';

/// Toko "UANG UNLIMITED": for one minute every purchase is free (cash stays topped up).
/// When it ends the real balance comes back plus everything earned meanwhile.
abstract final class Unlimited {
  static void activate(GameState s) {
    if (!s.unlimitedActive) {
      s.unlimitedStash = s.cash;
      s.unlimitedLifeStart = s.lifetimeEarned;
    }
    s.unlimitedLeft = Balance.unlimitedSeconds;
    s.cash = Balance.unlimitedCash;
  }

  /// Called by Simulator.step after income.
  static void tick(GameState s, double dt) {
    if (!s.unlimitedActive) return;
    s.unlimitedLeft -= dt;
    if (s.unlimitedLeft <= 0) {
      end(s);
    } else {
      s.cash = Balance.unlimitedCash;
    }
  }

  static void end(GameState s) {
    if (s.unlimitedLeft <= 0 && s.unlimitedStash == 0 && s.unlimitedLifeStart == 0) return;
    s.cash = s.unlimitedStash + (s.lifetimeEarned - s.unlimitedLifeStart);
    s.unlimitedLeft = 0;
    s.unlimitedStash = 0;
    s.unlimitedLifeStart = 0;
  }

  /// Drop it without restoring (model release resets cash anyway).
  static void cancel(GameState s) {
    s.unlimitedLeft = 0;
    s.unlimitedStash = 0;
    s.unlimitedLifeStart = 0;
  }
}
