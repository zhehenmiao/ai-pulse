import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_pulse/main.dart';

void main() {
  testWidgets('AiPulseFlutterApp renders Blue Archive Schale Lobby shell', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AiPulseFlutterApp()));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('任务'), findsOneWidget);
    expect(find.text('图鉴'), findsOneWidget);
    expect(find.text('招募'), findsOneWidget);
    expect(find.text('错题'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
    expect(find.text('MomoTalk'), findsOneWidget);
  });
}
