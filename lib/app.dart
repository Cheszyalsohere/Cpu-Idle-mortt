import 'package:flutter/material.dart';

import 'ui/screens/home_shell.dart';
import 'ui/theme/tokens.dart';

class SiliconRiseApp extends StatelessWidget {
  const SiliconRiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Silicon Rise',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomeShell(),
    );
  }
}
