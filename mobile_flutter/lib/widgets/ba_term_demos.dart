import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../providers/glossary_guide_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';
import 'ba_term_demos_extra.dart';

/// 通用 66 词动态可视化流程图（支持点击任意步骤高亮体验 + 一键逐步演示）
class BaFlowDiagram extends StatefulWidget {
  final List<FlowNodeModel> nodes;
  const BaFlowDiagram({super.key, required this.nodes});

  @override
  State<BaFlowDiagram> createState() => _BaFlowDiagramState();
}

class _BaFlowDiagramState extends State<BaFlowDiagram> {
  int _active = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _playFlow() {
    BaHaptics.button();
    _timer?.cancel();
    setState(() => _active = 0);
    _timer = Timer.periodic(const Duration(milliseconds: 520), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_active >= widget.nodes.length - 1) {
        t.cancel();
      } else {
        setState(() => _active++);
        BaHaptics.selection();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '机制流转图解（轻点节点或播放）',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: BaColors.inkTertiary,
              ),
            ),
            BaSpringTap(
              haptic: false,
              scaleTo: 0.94,
              onTap: _playFlow,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: BaColors.brandSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: BaColors.borderSky),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.play_arrow_rounded,
                        size: 14, color: BaColors.brandPrimary),
                    SizedBox(width: 3),
                    Text(
                      '动态走一遍',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: BaColors.brandPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < widget.nodes.length; i++) ...[
          GestureDetector(
            onTap: () {
              BaHaptics.selection();
              _timer?.cancel();
              setState(() => _active = i);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: i == _active ? BaColors.brandSoft : BaColors.bgSubtle,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: i == _active ? BaColors.brandPrimary : BaColors.borderSubtle,
                  width: i == _active ? 1.8 : 1.2,
                ),
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= _active
                          ? BaColors.brandPrimary
                          : BaColors.bgSurface,
                      border: Border.all(
                        color: i <= _active
                            ? BaColors.brandPrimary
                            : BaColors.borderSky,
                      ),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        fontFeatures: BaColors.tabular,
                        color: i <= _active
                            ? Colors.white
                            : BaColors.brandPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.nodes[i].label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: i == _active
                                ? BaColors.brandPrimary
                                : BaColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.nodes[i].detail,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: i == _active ? Colors.white : BaColors.bgSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: BaColors.borderSky),
                    ),
                    child: Text(
                      widget.nodes[i].tag,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: BaColors.brandPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < widget.nodes.length - 1)
            Padding(
              padding: const EdgeInsets.only(left: 24, top: 2, bottom: 2),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 2.5,
                height: 12,
                decoration: BoxDecoration(
                  color: i < _active ? BaColors.brandPrimary : BaColors.borderSky,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// 16 个核心大厂必考词条专属 120fps 交互演示路由
Widget? buildInteractiveTermDemo(String? demoType) {
  return switch (demoType) {
    'transformer' => const _TransformerDemo(),
    'self_attention' => const _SelfAttentionDemo(),
    'gqa' => const _GqaDemo(),
    'flash_attention' => const _FlashAttentionDemo(),
    'rope' => const _RopeDemo(),
    'moe' => const _MoeDemo(),
    'lora' => const _LoraDemo(),
    'grpo' => const _GrpoDemo(),
    'kv_cache' => const KvCacheDemo(),
    'paged_attention' => const PagedAttentionDemo(),
    'speculative' => const SpeculativeDemo(),
    'hnsw' => const HnswDemo(),
    'hybrid_rrf' => const HybridRrfDemo(),
    'react' => const ReactDemo(),
    'mcp' => const McpDemo(),
    'langgraph' => const LangGraphDemo(),
    _ => null,
  };
}

/// 共享 Demo 小胶囊按钮
class DemoChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color activeColor;

  const DemoChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.activeColor = BaColors.brandPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return BaSpringTap(
      haptic: false,
      scaleTo: 0.94,
      onTap: () {
        BaHaptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? activeColor : BaColors.bgSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? activeColor : BaColors.borderSky,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: active ? Colors.white : BaColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}

/// 1. Transformer 并行 vs RNN 串行演示
class _TransformerDemo extends StatefulWidget {
  const _TransformerDemo();

  @override
  State<_TransformerDemo> createState() => _TransformerDemoState();
}

class _TransformerDemoState extends State<_TransformerDemo> {
  static const _tokens = ['小猫', '追', '着', '一条', '小', '鱼'];
  bool _parallel = true;
  int _doneCount = 6;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _run() {
    BaHaptics.button();
    _timer?.cancel();
    setState(() => _doneCount = 0);
    if (_parallel) {
      _timer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) {
          setState(() => _doneCount = _tokens.length);
          BaHaptics.quizCorrect();
        }
      });
    } else {
      _timer = Timer.periodic(const Duration(milliseconds: 300), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_doneCount >= _tokens.length) {
          t.cancel();
        } else {
          setState(() => _doneCount++);
          BaHaptics.selection();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DemoChip(
              label: 'Transformer（全句并行）',
              active: _parallel,
              onTap: () {
                setState(() => _parallel = true);
                _run();
              },
            ),
            DemoChip(
              label: '传统 RNN（逐字排队）',
              active: !_parallel,
              activeColor: BaColors.inkSecondary,
              onTap: () {
                setState(() => _parallel = false);
                _run();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (int i = 0; i < _tokens.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < _tokens.length - 1 ? 5 : 0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i < _doneCount
                          ? (_parallel ? BaColors.brandPrimary : BaColors.sparkYellow)
                          : BaColors.bgSurface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: i < _doneCount
                            ? (_parallel
                                ? BaColors.brandPrimary
                                : BaColors.sparkYellowBorder)
                            : BaColors.borderSky,
                      ),
                    ),
                    child: Text(
                      _tokens[i],
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: i < _doneCount
                            ? (_parallel ? Colors.white : BaColors.sparkYellowInk)
                            : BaColors.inkSecondary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                _parallel
                    ? '1 步全亮！6 个字同时算完且直接互相看见'
                    : '耗时 6 步串行排队：第 6 个字必须死等前 5 个算完',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: BaColors.inkSecondary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            DemoChip(label: '再演示', active: false, onTap: _run),
          ],
        ),
      ],
    );
  }
}

/// 2. Self-Attention 点词看注意力权重分配
class _SelfAttentionDemo extends StatefulWidget {
  const _SelfAttentionDemo();

  @override
  State<_SelfAttentionDemo> createState() => _SelfAttentionDemoState();
}

class _SelfAttentionDemoState extends State<_SelfAttentionDemo> {
  static const _words = ['小猫', '追', '鱼', '因为', '它', '饿了'];
  static const _weights = <int, List<double>>{
    0: [0.52, 0.22, 0.14, 0.03, 0.05, 0.04],
    1: [0.38, 0.20, 0.32, 0.03, 0.04, 0.03],
    2: [0.16, 0.34, 0.42, 0.02, 0.04, 0.02],
    3: [0.08, 0.14, 0.06, 0.30, 0.16, 0.26],
    4: [0.72, 0.05, 0.12, 0.02, 0.04, 0.05], // 「它」高度关注「小猫」！
    5: [0.46, 0.08, 0.10, 0.06, 0.18, 0.12],
  };

  int _selected = 4; // 默认选中「它」

  @override
  Widget build(BuildContext context) {
    final row = _weights[_selected]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '点击任意一个词（默认看「它」），观察它把注意力分给了谁：',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: BaColors.inkSecondary,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (int i = 0; i < _words.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < _words.length - 1 ? 5 : 0),
                  child: GestureDetector(
                    onTap: () {
                      BaHaptics.selection();
                      setState(() => _selected = i);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _selected
                            ? BaColors.brandPrimary
                            : BaColors.brandPrimary
                                .withValues(alpha: (row[i] * 0.45).clamp(0.05, 0.45)),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: i == _selected
                              ? BaColors.brandPrimary
                              : BaColors.borderSky,
                          width: i == _selected ? 2 : 1.2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            _words[i],
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: i == _selected
                                  ? Colors.white
                                  : BaColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${(row[i] * 100).round()}%',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              fontFeatures: BaColors.tabular,
                              color: i == _selected
                                  ? Colors.white.withValues(alpha: 0.9)
                                  : BaColors.brandPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < _words.length; i++)
          if (row[i] >= 0.10)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      _words[i],
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: BaAnimatedProgressBar(
                      progress: row[i],
                      height: 8,
                      fillColor: i == 0 && _selected == 4
                          ? BaColors.momoPink
                          : BaColors.brandPrimary,
                      trackColor: BaColors.bgSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${(row[i] * 100).round()}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        fontFeatures: BaColors.tabular,
                        color: BaColors.brandPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// 3. MHA / GQA / MQA / MLA 显存对比演示
class _GqaDemo extends StatefulWidget {
  const _GqaDemo();

  @override
  State<_GqaDemo> createState() => _GqaDemoState();
}

class _GqaDemoState extends State<_GqaDemo> {
  static const _modes = [
    ('MHA', 8, 1.0, '8 个 Q 头配 8 份独立 KV，显存拉满 100%'),
    ('GQA', 2, 0.25, '每 4 个 Q 共享 1 组 KV，显存直降 75%，效果几乎无损'),
    ('MQA', 1, 0.125, '全员抢 1 份 KV，极省显存但表达力略掉点'),
    ('MLA', 1, 0.08, 'DeepSeek 联合低秩压缩，显存压到 <10% 还能保强效果！'),
  ];
  int _idx = 1; // 默认 GQA

  @override
  Widget build(BuildContext context) {
    final (name, kvCount, memRatio, desc) = _modes[_idx];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (int i = 0; i < _modes.length; i++)
              DemoChip(
                label: _modes[i].$1,
                active: i == _idx,
                onTap: () => setState(() => _idx = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const SizedBox(
              width: 54,
              child: Text('Q 查询头',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: BaColors.inkTertiary)),
            ),
            for (int i = 0; i < 8; i++)
              Expanded(
                child: Container(
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: BaColors.brandSoft,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: BaColors.borderSky),
                  ),
                  child: Text(
                    'Q${i + 1}',
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: BaColors.brandPrimary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const SizedBox(
              width: 54,
              child: Text('KV 记忆',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: BaColors.inkTertiary)),
            ),
            for (int i = 0; i < kvCount; i++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  height: 26,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: name == 'MLA' ? BaColors.momoPink : BaColors.brandPrimary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    name == 'MLA' ? '低秩压缩潜向量 c_KV' : 'KV${i + 1}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('KV Cache 显存占比',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BaColors.inkPrimary)),
            Text('${(memRatio * 100).round()}%',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  fontFeatures: BaColors.tabular,
                  color: BaColors.brandPrimary,
                )),
          ],
        ),
        const SizedBox(height: 6),
        BaAnimatedProgressBar(
          progress: memRatio,
          height: 9,
          fillColor: name == 'MLA' ? BaColors.momoPink : BaColors.brandPrimary,
          trackColor: BaColors.bgSurface,
        ),
        const SizedBox(height: 8),
        Text(desc, style: const TextStyle(fontSize: 12, color: BaColors.inkSecondary)),
      ],
    );
  }
}

/// 4. FlashAttention SRAM 书桌 vs HBM 大仓库搬砖演示
class _FlashAttentionDemo extends StatefulWidget {
  const _FlashAttentionDemo();

  @override
  State<_FlashAttentionDemo> createState() => _FlashAttentionDemoState();
}

class _FlashAttentionDemoState extends State<_FlashAttentionDemo> {
  bool _useFlash = true;

  @override
  Widget build(BuildContext context) {
    final trips = _useFlash ? 2 : 16;
    final memRatio = _useFlash ? 0.14 : 1.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DemoChip(
              label: 'FlashAttention（留 SRAM 算完）',
              active: _useFlash,
              onTap: () => setState(() => _useFlash = true),
            ),
            DemoChip(
              label: '传统 Attention（来回搬 HBM）',
              active: !_useFlash,
              activeColor: BaColors.wrong,
              onTap: () => setState(() => _useFlash = false),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: BaColors.bgSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: BaColors.borderSky),
                ),
                child: Column(
                  children: [
                    const Text('HBM 慢速大仓库',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: BaColors.inkPrimary)),
                    const SizedBox(height: 4),
                    Text(
                      _useFlash ? '不写 N×N 大表\n搬运仅 $trips 次' : '反复读写大表\n搬运高达 $trips 次',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: _useFlash ? BaColors.correct : BaColors.wrong,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(
                _useFlash ? Icons.bolt_rounded : Icons.sync_problem_rounded,
                color: _useFlash ? BaColors.brandPrimary : BaColors.wrong,
                size: 24,
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: BaColors.brandSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: BaColors.brandPrimary),
                ),
                child: Column(
                  children: [
                    const Text('SRAM 极速书桌',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: BaColors.brandPrimary)),
                    const SizedBox(height: 4),
                    Text(
                      _useFlash ? '分块在线 Softmax\n算完直接出答案' : '算完乘积就退回\n利用率极低',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BaColors.inkPrimary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('中间注意力显存占用',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BaColors.inkPrimary)),
            Text(
              _useFlash ? 'O(N) 极低' : 'O(N²) 爆炸',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: _useFlash ? BaColors.correct : BaColors.wrong,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        BaAnimatedProgressBar(
          progress: memRatio,
          height: 8,
          fillColor: _useFlash ? BaColors.correct : BaColors.wrong,
          trackColor: BaColors.bgSurface,
        ),
      ],
    );
  }
}

/// 5. RoPE 双指针表盘旋转夹角演示
class _RopeDemo extends StatefulWidget {
  const _RopeDemo();

  @override
  State<_RopeDemo> createState() => _RopeDemoState();
}

class _RopeDemoState extends State<_RopeDemo> {
  int _shift = 0; // 平移整体位置，保持 m - n = 3 不变！
  static const _gap = 3;

  @override
  Widget build(BuildContext context) {
    final posM = 1 + _shift;
    final posN = posM + _gap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final s in [0, 3, 6, 9])
              DemoChip(
                label: '位置 (${1 + s}, ${1 + s + _gap})',
                active: _shift == s,
                onTap: () => setState(() => _shift = s),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: _shift.toDouble()),
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
                builder: (_, val, __) => CustomPaint(
                  size: const Size(96, 96),
                  painter: _RopeDialPainter(posM: 1 + val, gap: _gap.toDouble()),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Q 在第 $posM 位 · K 在第 $posN 位',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      fontFeatures: BaColors.tabular,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: BaColors.brandSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '两指针夹角永远锁定 = 3 × 24° = 72°',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: BaColors.brandPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    '无论两个词一起挪到文章哪里，夹角始终只看相对距离 Δ = 3！',
                    style: TextStyle(fontSize: 11.5, height: 1.45, color: BaColors.inkSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RopeDialPainter extends CustomPainter {
  final double posM;
  final double gap;
  _RopeDialPainter({required this.posM, required this.gap});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 6;
    canvas.drawCircle(c, r, Paint()..color = BaColors.bgSurface);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = BaColors.borderSky
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    const stepRad = 24 * math.pi / 180;
    final a1 = -math.pi / 2 + posM * stepRad;
    final a2 = a1 + gap * stepRad;

    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.56),
      a1,
      gap * stepRad,
      true,
      Paint()..color = BaColors.brandPrimary.withValues(alpha: 0.16),
    );
    canvas.drawLine(
      c,
      Offset(c.dx + math.cos(a1) * (r - 6), c.dy + math.sin(a1) * (r - 6)),
      Paint()
        ..color = BaColors.brandPrimary
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      c,
      Offset(c.dx + math.cos(a2) * (r - 6), c.dy + math.sin(a2) * (r - 6)),
      Paint()
        ..color = BaColors.momoPink
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 4, Paint()..color = BaColors.inkPrimary);
  }

  @override
  bool shouldRepaint(_RopeDialPainter old) => old.posM != posM || old.gap != gap;
}

/// 6. MoE Router 动态路由 Top-2 专家演示
class _MoeDemo extends StatefulWidget {
  const _MoeDemo();

  @override
  State<_MoeDemo> createState() => _MoeDemoState();
}

class _MoeDemoState extends State<_MoeDemo> {
  static const _experts = ['代码', '数学', '中文', '英文', '逻辑', '通识'];
  static const _cases = [
    ('def sort():', [0, 4], 'Router 点名【代码 + 逻辑】2 位专家出诊'),
    ('∫ x² dx', [1, 4], 'Router 点名【数学 + 逻辑】2 位专家出诊'),
    ('床前明月光', [2, 5], 'Router 点名【中文 + 通识】2 位专家出诊'),
    ('Hello AI', [3, 5], 'Router 点名【英文 + 通识】2 位专家出诊'),
  ];
  int _caseIdx = 0;

  @override
  Widget build(BuildContext context) {
    final (_, activeIds, note) = _cases[_caseIdx];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (int i = 0; i < _cases.length; i++)
              DemoChip(
                label: _cases[i].$1,
                active: i == _caseIdx,
                onTap: () => setState(() => _caseIdx = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (int i = 0; i < _experts.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < _experts.length - 1 ? 5 : 0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: activeIds.contains(i)
                          ? BaColors.brandPrimary
                          : BaColors.bgSurface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: activeIds.contains(i)
                            ? BaColors.brandPrimary
                            : BaColors.borderSubtle,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _experts[i],
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: activeIds.contains(i)
                                ? Colors.white
                                : BaColors.inkTertiary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activeIds.contains(i) ? '激活' : '待命',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: activeIds.contains(i)
                                ? Colors.white.withValues(alpha: 0.9)
                                : BaColors.inkTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          '$note（算力仅用 33%，但 6 位专家都常驻显存）',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BaColors.inkSecondary),
        ),
      ],
    );
  }
}

/// 7. LoRA 冻结大矩阵 + 低秩旁路演示
class _LoraDemo extends StatefulWidget {
  const _LoraDemo();

  @override
  State<_LoraDemo> createState() => _LoraDemoState();
}

class _LoraDemoState extends State<_LoraDemo> {
  bool _useLora = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DemoChip(
              label: 'LoRA 旁路微调（0.4% 参数）',
              active: _useLora,
              onTap: () => setState(() => _useLora = true),
            ),
            DemoChip(
              label: '全参微调（100% 参数）',
              active: !_useLora,
              activeColor: BaColors.wrong,
              onTap: () => setState(() => _useLora = false),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              flex: 5,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                height: 68,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _useLora ? BaColors.bgSurface : BaColors.wrongSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _useLora ? BaColors.borderSky : BaColors.wrong,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  _useLora
                      ? '原权重 W (4096×4096)\n已冻结 · 零梯度开销'
                      : '原权重 W (4096×4096)\n全量更新 · 显存爆炸',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _useLora ? BaColors.inkSecondary : BaColors.wrong,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text('+', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _useLora ? BaColors.brandPrimary : BaColors.inkTertiary)),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: AnimatedOpacity(
                opacity: _useLora ? 1.0 : 0.25,
                duration: const Duration(milliseconds: 220),
                child: Container(
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: BaColors.brandPrimary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    'A (r=8) × B\n仅训 6.5 万参',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        BaAnimatedProgressBar(
          progress: _useLora ? 0.04 : 1.0,
          height: 8,
          fillColor: _useLora ? BaColors.correct : BaColors.wrong,
          trackColor: BaColors.bgSurface,
        ),
      ],
    );
  }
}

/// 8. GRPO 同组采样相对打分（无 Critic）演示
class _GrpoDemo extends StatefulWidget {
  const _GrpoDemo();

  @override
  State<_GrpoDemo> createState() => _GrpoDemoState();
}

class _GrpoDemoState extends State<_GrpoDemo> {
  static const _rounds = [
    [1, 0, 1, 0],
    [1, 1, 0, 1],
    [0, 1, 0, 0],
  ];
  int _round = 0;

  @override
  Widget build(BuildContext context) {
    final scores = _rounds[_round];
    final mean = scores.reduce((a, b) => a + b) / scores.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '同题采样 4 份答案 · 组均分 = ${mean.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                fontFeatures: BaColors.tabular,
                color: BaColors.inkPrimary,
              ),
            ),
            DemoChip(
              label: '换一组采样',
              active: false,
              onTap: () => setState(() => _round = (_round + 1) % _rounds.length),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (int i = 0; i < scores.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 3 ? 6 : 0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                    decoration: BoxDecoration(
                      color: scores[i] > mean
                          ? BaColors.correctSoft
                          : BaColors.wrongSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scores[i] > mean
                            ? BaColors.correct
                            : BaColors.wrongBorder,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text('答法 ${i + 1}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: BaColors.inkSecondary)),
                        const SizedBox(height: 2),
                        Text(
                          scores[i] == 1 ? '单测通过' : '单测失败',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: scores[i] == 1 ? BaColors.correct : BaColors.wrong,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          scores[i] > mean ? '↑ 强化' : '↓ 压制',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: scores[i] > mean ? BaColors.correct : BaColors.wrong,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
