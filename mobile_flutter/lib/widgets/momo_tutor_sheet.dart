import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/tts_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';
import 'ba_schale_ui.dart';
import 'ba_speak_button.dart';

Future<void> showMomoTutorSheet(
  BuildContext context, {
  String? lessonId,
  String? questionId,
  String? termId,
  String? selectedOptionId,
  String? contextTitle,
  TutorPersona initialPersona = TutorPersona.tutor,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    constraints: const BoxConstraints(maxWidth: double.infinity),
    backgroundColor: Colors.transparent,
    barrierColor: BaColors.inkPrimary.withValues(alpha: 0.34),
    builder: (_) => _MomoTutorSheetBody(
      lessonId: lessonId,
      questionId: questionId,
      termId: termId,
      selectedOptionId: selectedOptionId,
      contextTitle: contextTitle,
      initialPersona: initialPersona,
    ),
  );
}

class _ChatMsg {
  final String role;
  final String content;
  final TutorPersona persona;
  const _ChatMsg({required this.role, required this.content, required this.persona});
}

class _MomoTutorSheetBody extends ConsumerStatefulWidget {
  final String? lessonId;
  final String? questionId;
  final String? termId;
  final String? selectedOptionId;
  final String? contextTitle;
  final TutorPersona initialPersona;

  const _MomoTutorSheetBody({
    this.lessonId,
    this.questionId,
    this.termId,
    this.selectedOptionId,
    this.contextTitle,
    required this.initialPersona,
  });

  @override
  ConsumerState<_MomoTutorSheetBody> createState() => _MomoTutorSheetBodyState();
}

class _MomoTutorSheetBodyState extends ConsumerState<_MomoTutorSheetBody> {
  late TutorPersona _persona;
  String _contextLabel = 'MomoTalk · AI 随堂助教';
  List<String> _suggestions = const [];
  final List<_ChatMsg> _messages = [];
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _persona = widget.initialPersona;
    _loadSuggestions();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSuggestions() async {
    try {
      final repo = ref.read(apiRepositoryProvider);
      final res = await repo.getTutorSuggestions(
        lessonId: widget.lessonId,
        questionId: widget.questionId,
        termId: widget.termId,
        persona: _persona,
      );
      if (!mounted) return;
      setState(() {
        _contextLabel = widget.contextTitle ?? res.contextLabel;
        _suggestions = res.suggestions;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _contextLabel = widget.contextTitle ?? 'MomoTalk AI 助教';
        _suggestions = const [
          '用大白话再讲一遍这个概念',
          '模拟大厂面试官对我发起追问',
          '给我 30 秒高分口述模板',
        ];
      });
    }
  }

  Future<void> _send([String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending) return;
    BaHaptics.button();

    final history = _messages
        .map((m) => {'role': m.role, 'content': m.content})
        .toList();

    setState(() {
      _messages.add(_ChatMsg(role: 'user', content: text, persona: _persona));
      _inputCtrl.clear();
      _sending = true;
    });
    _scrollToBottom();

    try {
      final repo = ref.read(apiRepositoryProvider);
      final res = await repo.chatTutor(
        lessonId: widget.lessonId,
        questionId: widget.questionId,
        termId: widget.termId,
        selectedOptionId: widget.selectedOptionId,
        persona: _persona,
        message: text,
        history: history.length > 8 ? history.sublist(history.length - 8) : history,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMsg(role: 'assistant', content: res.reply, persona: res.persona));
        if (res.followUpSuggestions.isNotEmpty) {
          _suggestions = res.followUpSuggestions;
        }
      });
      if (ref.read(ttsProvider).config.autoPlayMomo) {
        ref.read(ttsProvider.notifier).speak(
              id: 'momo_msg_${_messages.length - 1}',
              text: res.reply,
            );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMsg(
          role: 'assistant',
          content: '暂时无法连接助教：${e.toString().replaceFirst('Exception: ', '')}',
          persona: _persona,
        ));
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isInterviewer = _persona == TutorPersona.interviewer;
    final customAvatar = ref.watch(settingsProvider).customAvatarImagePath;
    final hasAvatar = !isInterviewer && hasValidCustomImage(customAvatar);
    final accent = isInterviewer ? BaColors.brandPrimary : BaColors.momoPink;
    final accentSoft = isInterviewer ? BaColors.brandSoft : BaColors.momoPinkSoft;
    final accentBorder = isInterviewer ? BaColors.borderSky : BaColors.momoPinkBorder;
    final accentInk = isInterviewer ? BaColors.brandPrimary : BaColors.momoPinkDepth;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final screenH = MediaQuery.of(context).size.height;
    final sheetHeight = (screenH * 0.84).clamp(420.0, 760.0);

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: math.min(sheetHeight, math.max(320.0, screenH - bottomInset - 24)),
          ),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: BaColors.bgCanvas,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: BaColors.floatingShadow,
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: Column(
              children: [
                // Animated MomoTalk Header Banner
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  color: accent,
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: BaColors.bgSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: hasAvatar
                            ? SchaleArtwork(
                                customFilePath: customAvatar,
                                fit: BoxFit.cover,
                              )
                            : Icon(
                                isInterviewer
                                    ? Icons.work_rounded
                                    : Icons.favorite_rounded,
                                size: 18,
                                color: accent,
                              ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isInterviewer ? '大厂面试官 · 压力追问' : 'MomoTalk · AI 随堂助教',
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                                color: BaColors.inkInverse,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _contextLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                      ),
                    ],
                  ),
                ),

                // Persona Switcher
                Container(
                  color: BaColors.bgSurface,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: _PersonaPill(
                          active: !isInterviewer,
                          label: '温柔随堂助教',
                          icon: Icons.favorite_rounded,
                          activeBg: BaColors.momoPinkSoft,
                          activeBorder: BaColors.momoPinkBorder,
                          activeFg: BaColors.momoPinkDepth,
                          onTap: () {
                            BaHaptics.selection();
                            setState(() => _persona = TutorPersona.tutor);
                            _loadSuggestions();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PersonaPill(
                          active: isInterviewer,
                          label: '大厂模拟面试官',
                          icon: Icons.work_rounded,
                          activeBg: BaColors.brandSoft,
                          activeBorder: BaColors.borderSky,
                          activeFg: BaColors.brandPrimary,
                          onTap: () {
                            BaHaptics.selection();
                            setState(() => _persona = TutorPersona.interviewer);
                            _loadSuggestions();
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // Chat Messages
                Expanded(
                  child: ListView(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_messages.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: accentSoft,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: accentBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isInterviewer
                                    ? '准备好了吗？我是你的 AI Agent 模拟一面官'
                                    : '卡壳了？直接点下面快捷问题或随便追问',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: BaColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                isInterviewer
                                    ? '已自动绑定当前考点。我会用大厂真实面试口径对你发起二轮追问并点评思路漏洞。'
                                    : '已自动同步你当前学习的微课、题目或名词卡片，不用手动复制题干。',
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: BaColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),
                      for (final m in _messages) _buildBubble(m),
                      if (_sending)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                            decoration: BoxDecoration(
                              color: BaColors.bgSurface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: BaColors.borderSubtle),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _WaveDots(color: accent),
                                const SizedBox(width: 10),
                                Text(
                                  isInterviewer ? '面试官正在组织追问' : '助教正在整理通俗解析',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: BaColors.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ).animate().fadeIn(duration: 180.ms).scale(begin: const Offset(0.95, 0.95)),
                        ),
                    ],
                  ),
                ),

                // Quick-Ask Chips
                if (_suggestions.isNotEmpty)
                  Container(
                    height: 50,
                    decoration: const BoxDecoration(
                      color: BaColors.bgSurface,
                      border: Border(top: BorderSide(color: BaColors.borderSubtle)),
                    ),
                    child: BaHorizontalFade(
                      fadeColor: BaColors.bgSurface,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(14, 8, 28, 8),
                        itemCount: _suggestions.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) => BaSpringTap(
                          scaleTo: 0.96,
                          onTap: () => _send(_suggestions[idx]),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            decoration: BoxDecoration(
                              color: BaColors.bgSurface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: accentBorder),
                            ),
                            child: Text(
                              _suggestions[idx],
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: accentInk,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Composer (extends cleanly into bottom safe area, zero gap)
                Container(
                  color: BaColors.bgSurface,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputCtrl,
                              onSubmitted: (_) => _send(),
                              style: const TextStyle(fontSize: 14, color: BaColors.inkPrimary),
                              decoration: InputDecoration(
                                hintText: isInterviewer
                                    ? '输入你的面试回答思路，让面试官打分追问…'
                                    : '输入你的疑问，例如：GRPO 和 DPO 怎么选？',
                                hintStyle: const TextStyle(
                                    color: BaColors.inkTertiary, fontSize: 13.5),
                                filled: true,
                                fillColor: BaColors.bgSubtle,
                                contentPadding:
                                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide:
                                      const BorderSide(color: BaColors.borderSky, width: 1.5),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: accent, width: 1.8),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          BaSpringTap(
                            scaleTo: 0.92,
                            onTap: () => _send(),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.send_rounded,
                                  color: Colors.white, size: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBubble(_ChatMsg m) {
    final isUser = m.role == 'user';
    final bg = isUser
        ? (m.persona == TutorPersona.interviewer ? BaColors.brandPrimary : BaColors.momoPink)
        : BaColors.bgSurface;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        constraints: const BoxConstraints(maxWidth: 440),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 6),
            bottomRight: Radius.circular(isUser ? 6 : 18),
          ),
          border: isUser ? null : Border.all(color: BaColors.borderSubtle, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ..._parseLines(m.content, isUser),
            if (!isUser) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: BaSpeakButton(
                  id: 'momo_msg_${_messages.indexOf(m)}',
                  compact: true,
                  label: '语音播报',
                  accentColor: m.persona == TutorPersona.interviewer
                      ? BaColors.brandPrimary
                      : BaColors.momoPinkDepth,
                  text: m.content,
                ),
              ),
            ],
          ],
        ),
      ).animate().fadeIn(duration: 220.ms).slideY(begin: 0.12, end: 0, curve: Curves.easeOutCubic),
    );
  }

  List<Widget> _parseLines(String content, bool isUser) {
    final lines = content.split('\n');
    return [
      for (int i = 0; i < lines.length; i++)
        if (lines[i].startsWith('> ') && !isUser)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: BaColors.brandSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: BaColors.borderSky),
            ),
            child: BaRichText(
              text: lines[i].substring(2),
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.55,
                color: BaColors.inkPrimary,
              ),
            ),
          )
        else
          Padding(
            padding: EdgeInsets.only(top: i > 0 ? 4 : 0),
            child: BaRichText(
              text: lines[i],
              codeBg: isUser ? Colors.white.withValues(alpha: 0.2) : BaColors.brandSoft,
              codeFg: isUser ? Colors.white : BaColors.brandPrimary,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.55,
                fontWeight: isUser ? FontWeight.w600 : FontWeight.w500,
                color: isUser ? BaColors.inkInverse : BaColors.inkPrimary,
              ),
            ),
          ),
    ];
  }
}

class _PersonaPill extends StatelessWidget {
  final bool active;
  final String label;
  final IconData icon;
  final Color activeBg;
  final Color activeBorder;
  final Color activeFg;
  final VoidCallback onTap;

  const _PersonaPill({
    required this.active,
    required this.label,
    required this.icon,
    required this.activeBg,
    required this.activeBorder,
    required this.activeFg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaSpringTap(
      scaleTo: 0.96,
      haptic: false,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: active ? activeBg : BaColors.bgSubtle,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? activeBorder : BaColors.borderSubtle),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: active ? activeFg : BaColors.inkTertiary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: active ? activeFg : BaColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaveDots extends StatefulWidget {
  final Color color;
  const _WaveDots({required this.color});

  @override
  State<_WaveDots> createState() => _WaveDotsState();
}

class _WaveDotsState extends State<_WaveDots> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final phase = (_ctrl.value * 2 * math.pi) - i * 0.9;
          final dy = math.sin(phase).clamp(0.0, 1.0) * -5.0;
          return Transform.translate(
            offset: Offset(0, dy),
            child: Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
            ),
          );
        }),
      ),
    );
  }
}
