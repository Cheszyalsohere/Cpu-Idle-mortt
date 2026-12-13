// Kuis Kamus (Asisten Rig): "komponen mana yang ...?" built from Kamus entries.
// Pure Dart; the UI passes the entries in.

import 'dart:math' as math;

class QuizSource {
  const QuizSource({required this.id, required this.name, required this.text});
  final String id, name, text;
}

class QuizQuestion {
  const QuizQuestion({required this.prompt, required this.options, required this.answer, required this.id});

  /// Clue text with the component's name hidden.
  final String prompt;
  final List<String> options;

  /// Index of the right option.
  final int answer;

  /// Kamus id of the right answer (to open its entry afterwards).
  final String id;
}

abstract final class Quiz {
  static const optionCount = 3;

  /// A random question from [sources] (needs at least [optionCount]).
  static QuizQuestion next(List<QuizSource> sources, math.Random rng) {
    final pick = sources[rng.nextInt(sources.length)];
    final others = [...sources.where((s) => s.name != pick.name)]..shuffle(rng);
    final options = [pick.name, ...others.take(optionCount - 1).map((s) => s.name)]..shuffle(rng);
    return QuizQuestion(
      prompt: hideName(pick.text, pick.name),
      options: options,
      answer: options.indexOf(pick.name),
      id: pick.id,
    );
  }

  /// Replaces the name (and its first word, e.g. "Memory" of "Memory (HBM)") with "___".
  static String hideName(String text, String name) {
    var out = text;
    final words = {name, name.split(' ').first, name.replaceAll(RegExp(r'\s*\(.*\)'), '')};
    for (final w in words.where((w) => w.length >= 3)) {
      out = out.replaceAll(RegExp(RegExp.escape(w), caseSensitive: false), '___');
    }
    return out;
  }
}
