import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_pulse/main.dart';

void main() {
  testWidgets('AiPulseFlutterApp renders 5-tab Schale navigation shell', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AiPulseFlutterApp()));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('大厅'), findsOneWidget);
    expect(find.text('招募'), findsOneWidget);
    expect(find.text('刷题'), findsOneWidget);
    expect(find.text('词典'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
  });
}
