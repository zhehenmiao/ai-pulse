import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/app_provider.dart';
import 'providers/glossary_guide_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/home_screen.dart';
import 'theme/ba_tokens.dart';
import 'widgets/ba_shittim_intro_overlay.dart';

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
      title: '蔚蓝智档 · Blue Pulse',
      debugShowCheckedModeBanner: false,
      theme: BaTheme.build(),
      home: const SchaleLobbyShell(),
    );
  }
}

/// 竖屏沉浸式「蔚蓝智档 · Blue Pulse」夏莱大厅主壳（带 120Hz 什亭之匣开屏接入演出）
class SchaleLobbyShell extends ConsumerStatefulWidget {
  const SchaleLobbyShell({super.key});

  @override
  ConsumerState<SchaleLobbyShell> createState() => _SchaleLobbyShellState();
}

class _SchaleLobbyShellState extends ConsumerState<SchaleLobbyShell> {
  bool _introDone = false;

  @override
  void initState() {
    super.initState();
    // Pre-warm glossary rich guides & app state in parallel with the 1.3s intro!
    Future.microtask(() {
      ref.read(glossaryGuidesProvider);
      ref.read(appControllerProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final showIntro =
        !_introDone && settings.showIntroAnimation && !settings.reducedMotion;

    return Stack(
      fit: StackFit.expand,
      children: [
        const HomeScreen(),
        if (showIntro)
          BaShittimIntroOverlay(
            senseiName: settings.senseiName,
            onFinished: () {
              if (mounted) setState(() => _introDone = true);
            },
          ),
      ],
    );
  }
}
