// Model release (prestige) state, CLAUDE.md 6.16. Pure Dart.

/// Permanent upgrades bought with Parameters (P).
enum PrestigeId { modelScale, seedFunding, fastFab, longContext, jobBoost, headStart, autoTuner }

/// Everything about model releases. Survives a release (except [runEarned], which restarts).
class PrestigeState {
  PrestigeState({
    this.modelVersion = 1,
    this.parameters = 0,
    this.pEarnedThisVersion = 0,
    this.runEarned = 0,
    Map<PrestigeId, int>? levels,
    this.autoUpgrade = true,
  }) : levels = levels ?? {};

  int modelVersion;

  /// Unspent Parameters.
  double parameters;
  double pEarnedThisVersion;

  /// Money earned since the last release.
  double runEarned;
  final Map<PrestigeId, int> levels;

  /// Auto-upgrade switch (only works once autoTuner is bought).
  bool autoUpgrade;

  int level(PrestigeId id) => levels[id] ?? 0;

  PrestigeState copy() => PrestigeState(
        modelVersion: modelVersion,
        parameters: parameters,
        pEarnedThisVersion: pEarnedThisVersion,
        runEarned: runEarned,
        levels: Map.of(levels),
        autoUpgrade: autoUpgrade,
      );

  Map<String, dynamic> toJson() => {
        'modelVersion': modelVersion,
        'parameters': parameters,
        'pEarnedThisVersion': pEarnedThisVersion,
        'runEarned': runEarned,
        'levels': {for (final e in levels.entries) e.key.name: e.value},
        'autoUpgrade': autoUpgrade,
      };

  static PrestigeState fromJson(Map<String, dynamic> j) {
    double d(String k) => (j[k] as num? ?? 0).toDouble();
    return PrestigeState(
      modelVersion: (j['modelVersion'] as num? ?? 1).toInt(),
      parameters: d('parameters'),
      pEarnedThisVersion: d('pEarnedThisVersion'),
      runEarned: d('runEarned'),
      levels: {
        for (final e in (j['levels'] as Map<String, dynamic>? ?? const {}).entries)
          if (PrestigeId.values.any((p) => p.name == e.key)) PrestigeId.values.byName(e.key): (e.value as num).toInt(),
      },
      autoUpgrade: j['autoUpgrade'] as bool? ?? true,
    );
  }
}
