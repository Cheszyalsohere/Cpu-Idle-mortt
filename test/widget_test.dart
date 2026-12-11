import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:silicon_rise/app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('app boots to Rig with bottom nav', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SiliconRiseApp()));
    await tester.pump();

    for (final label in ['Toko', 'Misi', 'Lab', 'Koleksi', 'Global']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('RIG'), findsOneWidget);

    await tester.tap(find.text('Lab'));
    await tester.pump();
    expect(find.text('LAB'), findsOneWidget);

    await tester.tap(find.text('Toko'));
    await tester.pump();
    expect(find.text('Toko: Segera'), findsOneWidget);
  });
}
