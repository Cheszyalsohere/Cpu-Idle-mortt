import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/stress.dart';

const stressAsset = 'assets/data/stress_tests.json';

List<StressScenario> parseStress(String json) => [
      for (final j in jsonDecode(json) as List) StressScenario.fromJson(j as Map<String, dynamic>),
    ];

final stressScenariosProvider =
    FutureProvider<List<StressScenario>>((ref) async => parseStress(await rootBundle.loadString(stressAsset)));
