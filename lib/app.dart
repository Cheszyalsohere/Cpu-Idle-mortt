import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/theme_controller.dart';
import 'ui/screens/home_shell.dart';
import 'ui/theme/tokens.dart';

class SiliconRiseApp extends ConsumerWidget {
  const SiliconRiseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'Silicon Rise',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(RigColors.light),
      darkTheme: buildTheme(RigColors.dark),
      themeMode: mode,
      builder: (context, child) {
        final c = context.rig;
        // Status & navigation bar follow the theme.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness: c.isDark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: c.bg,
            systemNavigationBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
          ),
          child: child!,
        );
      },
      home: const HomeShell(),
    );
  }
}
