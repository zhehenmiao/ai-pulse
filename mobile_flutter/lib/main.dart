import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/app_provider.dart';
import 'providers/gacha_provider.dart';
import 'providers/glossary_guide_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/glossary_screen.dart';
import 'screens/home_screen.dart';
import 'screens/practice_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/recruit_screen.dart';
import 'theme/ba_tokens.dart';
import 'utils/ba_haptics.dart';
import 'widgets/ba_schale_ui.dart';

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
      home: const MainTabsShell(),
    );
  }
}

class MainTabsShell extends ConsumerStatefulWidget {
  const MainTabsShell({super.key});

  @override
  ConsumerState<MainTabsShell> createState() => _MainTabsShellState();
}

class _MainTabsShellState extends ConsumerState<MainTabsShell>
    with SingleTickerProviderStateMixin {
  int _tabIndex = 0;
  late final AnimationController _tabAnim;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _tabAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
      value: 1.0,
    );
    _pages = [
      HomeScreen(onSwitchTab: _switchTab),
      const RecruitScreen(),
      const PracticeScreen(),
      const GlossaryScreen(),
      const ProfileScreen(),
    ];
    // Pre-warm glossary rich guides in background isolate so Glossary & Term Detail open in 0ms
    Future.microtask(() => ref.read(glossaryGuidesProvider));
  }

  @override
  void dispose() {
    _tabAnim.dispose();
    super.dispose();
  }

  void _switchTab(int idx) {
    if (_tabIndex == idx) return;
    BaHaptics.selection();
    setState(() => _tabIndex = idx);
    if (BaHaptics.reducedMotion) {
      _tabAnim.value = 1.0;
    } else {
      _tabAnim.forward(from: 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(settingsProvider);
    final mistakesCount = ref.watch(appControllerProvider).mistakes.length;
    final hasFreePull = ref.watch(gachaProvider).hasFreePullToday;
    final curved = CurvedAnimation(parent: _tabAnim, curve: Curves.easeOutCubic);

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: RepaintBoundary(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.012),
              end: Offset.zero,
            ).animate(curved),
            child: IndexedStack(
              index: _tabIndex,
              children: _pages,
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: BaColors.bgSurface,
          border: Border(top: BorderSide(color: BaColors.borderSky, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                _NavItem(
                  active: _tabIndex == 0,
                  icon: Icons.dashboard_rounded,
                  label: '大厅',
                  onTap: () => _switchTab(0),
                ),
                _NavItem(
                  active: _tabIndex == 1,
                  icon: Icons.auto_awesome_rounded,
                  label: '招募',
                  highlightPink: true,
                  dotBadge: hasFreePull,
                  onTap: () => _switchTab(1),
                ),
                _NavItem(
                  active: _tabIndex == 2,
                  icon: Icons.bolt_rounded,
                  label: '刷题',
                  badgeCount: mistakesCount,
                  onTap: () => _switchTab(2),
                ),
                _NavItem(
                  active: _tabIndex == 3,
                  icon: Icons.style_rounded,
                  label: '词典',
                  onTap: () => _switchTab(3),
                ),
                _NavItem(
                  active: _tabIndex == 4,
                  icon: Icons.person_rounded,
                  label: '我的',
                  onTap: () => _switchTab(4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final bool active;
  final IconData icon;
  final String label;
  final int badgeCount;
  final bool dotBadge;
  final bool highlightPink;
  final VoidCallback onTap;

  const _NavItem({
    required this.active,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount = 0,
    this.dotBadge = false,
    this.highlightPink = false,
  });

  @override
  Widget build(BuildContext context) {
    final activeFg =
        highlightPink ? SchaleTokens.ssrPink : BaColors.brandPrimary;
    final activeBg =
        highlightPink ? SchaleTokens.ssrSoft : BaColors.brandSoft;
    final color = active ? activeFg : BaColors.inkTertiary;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.skewX(SchaleTokens.skew),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
                    decoration: BoxDecoration(
                      color: active ? activeBg : activeBg.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: active
                            ? activeFg.withValues(alpha: 0.32)
                            : activeFg.withValues(alpha: 0),
                        width: 1.1,
                      ),
                    ),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.skewX(-SchaleTokens.skew),
                      child: Icon(icon, size: 21, color: color),
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Positioned(
                    right: -2,
                    top: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: BaColors.momoPink,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$badgeCount',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  )
                else if (dotBadge)
                  Positioned(
                    right: 2,
                    top: -1,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: SchaleTokens.ssrPink,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
