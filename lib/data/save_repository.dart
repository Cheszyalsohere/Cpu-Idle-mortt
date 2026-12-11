import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/game_state.dart';

/// Game save as one JSON string in shared_preferences (CLAUDE.md 5).
class SaveRepository {
  static const key = 'save_v1';

  Future<GameState?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(key);
    if (text == null) return null;
    try {
      return GameState.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } on Object {
      return null; // corrupt save → start fresh rather than crash
    }
  }

  Future<void> save(GameState s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(s.toJson()));
  }
}
