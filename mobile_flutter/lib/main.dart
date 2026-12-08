import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/app_provider.dart';
import 'providers/glossary_guide_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/home_screen.dart';
import 'theme/ba_tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const ProviderScope(child: AiPulseFlutterApp()));
}

class AiPulseFlutterApp extends StatelessWidget {
  const AiPulseFlutterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '智阶 · AI Pulse',
      debugShowCheckedModeBanner: false,
      theme: BaTheme.build(),
      home: const SchaleLobbyShell(),
    );
  }
}

/// 竖屏沉浸式碧蓝档案（SCHALE）游戏大厅主壳
class SchaleLobbyShell extends ConsumerStatefulWidget {
  const SchaleLobbyShell({super.key});

  @override
  ConsumerState<SchaleLobbyShell> createState() => _SchaleLobbyShellState();
}

class _SchaleLobbyShellState extends ConsumerState<SchaleLobbyShell> {
  @override
  void initState() {
    super.initState();
    // Pre-warm glossary rich guides & app state immediately so every screen opens in 0ms
    Future.microtask(() {
      ref.read(glossaryGuidesProvider);
      ref.read(appControllerProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(settingsProvider);
    return const HomeScreen();
  }
}
