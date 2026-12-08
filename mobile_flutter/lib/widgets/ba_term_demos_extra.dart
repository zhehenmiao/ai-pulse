import 'package:flutter/material.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';
import 'ba_term_demos.dart';

/// 9. KV Cache 增量复用 vs 重复全算演示
class KvCacheDemo extends StatefulWidget {
  const KvCacheDemo({super.key});

  @override
  State<KvCacheDemo> createState() => _KvCacheDemoState();
}

class _KvCacheDemoState extends State<KvCacheDemo> {
  static const _seq = ['AI', '智能', '体', '正', '在', '思考'];
  bool _cacheOn = true;
  int _len = 4;

  @override
  Widget build(BuildContext context) {
    final opsThisStep = _cacheOn ? 1 : _len;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            DemoChip(
              label: '开启 KV Cache',
              active: _cacheOn,
              onTap: () => setState(() => _cacheOn = true),
            ),
            DemoChip(
              label: '关闭缓存（重算）',
              active: !_cacheOn,
              activeColor: BaColors.wrong,
              onTap: () => setState(() => _cacheOn = false),
            ),
            DemoChip(
              label: _len >= _seq.length ? '重置长度' : '+ 吐下 1 个字',
              active: false,
              onTap: () => setState(() => _len = _len >= _seq.length ? 2 : _len + 1),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (int i = 0; i < _len; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < _len - 1 ? 5 : 0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == _len - 1
                          ? BaColors.brandPrimary
                          : (_cacheOn ? BaColors.brandSoft : BaColors.wrongSoft),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: i == _len - 1
                            ? BaColors.brandPrimary
                            : (_cacheOn ? BaColors.borderSky : BaColors.wrongBorder),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _seq[i],
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: i == _len - 1
                                ? Colors.white
                                : (_cacheOn ? BaColors.brandPrimary : BaColors.wrong),
                          ),
                        ),
                        Text(
                          i == _len - 1
                              ? '新算'
                              : (_cacheOn ? '复用' : '重算!'),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: i == _len - 1
                                ? Colors.white.withValues(alpha: 0.9)
                                : (_cacheOn ? BaColors.brandAccent : BaColors.wrong),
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
          '本步投影计算量：$opsThisStep 个词（${_cacheOn ? "历史全部读缓存跳过，只算最新 1 个字！" : "每次都要把前 $_len 个字全算一遍！"}）',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            fontFeatures: BaColors.tabular,
            color: BaColors.inkSecondary,
          ),
        ),
      ],
    );
  }
}

/// 10. PagedAttention 显存分页 vs 连续预留碎片演示
class PagedAttentionDemo extends StatefulWidget {
  const PagedAttentionDemo({super.key});

  @override
  State<PagedAttentionDemo> createState() => _PagedAttentionDemoState();
}

class _PagedAttentionDemoState extends State<PagedAttentionDemo> {
  bool _paged = true;

  @override
  Widget build(BuildContext context) {
    // 16 块物理显存槽位：0=空浪费, 1=用户A, 2=用户B, 3=共享前缀
    final slots = _paged
        ? [3, 3, 1, 1, 2, 2, 2, 1, 2, 1, 2, 1, 2, 1, 2, 0]
        : [1, 1, 0, 0, 0, 0, 0, 0, 2, 2, 2, 0, 0, 0, 0, 0];
    final util = _paged ? 0.94 : 0.31;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DemoChip(
              label: 'PagedAttention 分页（94%）',
              active: _paged,
              onTap: () => setState(() => _paged = true),
            ),
            DemoChip(
              label: '传统连续预留（31%）',
              active: !_paged,
              activeColor: BaColors.wrong,
              onTap: () => setState(() => _paged = false),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 16,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 8,
            mainAxisSpacing: 5,
            crossAxisSpacing: 5,
            childAspectRatio: 1.25,
          ),
          itemBuilder: (_, i) {
            final v = slots[i];
            final (bg, fg, txt) = switch (v) {
              3 => (BaColors.sparkYellow, BaColors.sparkYellowInk, '共'),
              1 => (BaColors.brandPrimary, Colors.white, 'A'),
              2 => (BaColors.momoPink, Colors.white, 'B'),
              _ => (BaColors.bgSurface, BaColors.inkTertiary, '空'),
            };
            return AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: v == 0 ? BaColors.borderSubtle : bg,
                ),
              ),
              child: Text(
                txt,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: fg),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        BaAnimatedProgressBar(
          progress: util,
          height: 8,
          fillColor: _paged ? BaColors.correct : BaColors.wrong,
          trackColor: BaColors.bgSurface,
        ),
        const SizedBox(height: 6),
        Text(
          _paged
              ? '页表打散按需分配 + 黄色块共享系统前缀，显存几乎零浪费！'
              : '每个用户强占一整排连续空间，大量「空」格白白闲置！',
          style: const TextStyle(fontSize: 11.5, color: BaColors.inkSecondary),
        ),
      ],
    );
  }
}

/// 11. Speculative Decoding 投机采样草稿 + 批量验卷演示
class SpeculativeDemo extends StatefulWidget {
  const SpeculativeDemo({super.key});

  @override
  State<SpeculativeDemo> createState() => _SpeculativeDemoState();
}

class _SpeculativeDemoState extends State<SpeculativeDemo> {
  // 0=待命, 1=小模型起草4词, 2=大模型并行批改完成
  int _phase = 2;

  @override
  Widget build(BuildContext context) {
    final tokens = [
      ('def', true),
      ('sort(', true),
      ('arr):', true),
      (_phase == 2 ? 'return' : 'print', _phase != 2),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _phase == 0
                  ? '准备生成下一批代码 Token'
                  : _phase == 1
                      ? '第 1 步：小草稿模型 5ms 连猜 4 词'
                      : '第 2 步：大模型 1 次并行验卷（3 过 + 1 改）',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: BaColors.inkPrimary,
              ),
            ),
            DemoChip(
              label: '切换阶段',
              active: false,
              onTap: () {
                setState(() => _phase = (_phase + 1) % 3);
                if (_phase == 2) BaHaptics.quizCorrect();
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (int i = 0; i < tokens.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 3 ? 5 : 0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _phase == 0
                          ? BaColors.bgSurface
                          : _phase == 1
                              ? BaColors.brandSoft
                              : (i < 3
                                  ? BaColors.correctSoft
                                  : BaColors.sparkYellowSoft),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: _phase == 0
                            ? BaColors.borderSubtle
                            : _phase == 1
                                ? BaColors.borderSky
                                : (i < 3
                                    ? BaColors.correct
                                    : BaColors.sparkYellowBorder),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _phase == 0 ? '...' : tokens[i].$1,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _phase == 0
                              ? '待生成'
                              : _phase == 1
                                  ? '草稿猜'
                                  : (i < 3 ? '秒通过' : '当场改'),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: _phase == 2
                                ? (i < 3
                                    ? BaColors.correct
                                    : BaColors.sparkYellowInk)
                                : BaColors.brandPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          '大模型只跑 1 次显存读取，一口气产出 4 个严格无损 Token！',
          style: TextStyle(fontSize: 11.5, color: BaColors.inkSecondary),
        ),
      ],
    );
  }
}

/// 12. HNSW 高铁 → 地铁 → 步行三层跳表搜索演示
class HnswDemo extends StatefulWidget {
  const HnswDemo({super.key});

  @override
  State<HnswDemo> createState() => _HnswDemoState();
}

class _HnswDemoState extends State<HnswDemo> {
  int _layer = 2; // 0=顶层高铁, 1=中层地铁, 2=底层步行精准命中

  @override
  Widget build(BuildContext context) {
    final layers = [
      ('Layer 2 · 高铁高速层', 2, '只放 2 个稀疏枢纽点，一跳跨越整个空间'),
      ('Layer 1 · 地铁区域层', 4, '跳进目标片区，缩小到附近 4 个候选'),
      ('Layer 0 · 街道全量层', 8, '走 2 步精准锁定 Top-1 最近邻向量！'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 8,
          children: [
            DemoChip(label: '1. 高铁粗跳', active: _layer == 0, onTap: () => setState(() => _layer = 0)),
            DemoChip(label: '2. 地铁缩圈', active: _layer == 1, onTap: () => setState(() => _layer = 1)),
            DemoChip(label: '3. 步行命中', active: _layer == 2, onTap: () => setState(() => _layer = 2)),
          ],
        ),
        const SizedBox(height: 11),
        for (int l = 0; l < layers.length; l++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: l == _layer ? BaColors.brandSoft : BaColors.bgSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: l == _layer ? BaColors.brandPrimary : BaColors.borderSubtle,
                  width: l == _layer ? 1.6 : 1,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 108,
                    child: Text(
                      layers[l].$1,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: l == _layer ? BaColors.brandPrimary : BaColors.inkSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(layers[l].$2, (n) {
                        final isTarget = l == 2 && n == 5;
                        final isPath = (l == 0 && n == 1) ||
                            (l == 1 && n == 2) ||
                            (l == 2 && (n == 4 || n == 5));
                        return Container(
                          width: isTarget ? 14 : 10,
                          height: isTarget ? 14 : 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isTarget && _layer == 2
                                ? BaColors.momoPink
                                : (isPath && l <= _layer
                                    ? BaColors.brandPrimary
                                    : BaColors.borderSky),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Text(layers[_layer].$3,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BaColors.inkSecondary)),
      ],
    );
  }
}

/// 13. Hybrid Search + RRF 双榜名次融合演示
class HybridRrfDemo extends StatefulWidget {
  const HybridRrfDemo({super.key});

  @override
  State<HybridRrfDemo> createState() => _HybridRrfDemoState();
}

class _HybridRrfDemoState extends State<HybridRrfDemo> {
  bool _fused = true;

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
              label: 'RRF 融合总榜',
              active: _fused,
              onTap: () => setState(() => _fused = true),
            ),
            DemoChip(
              label: '查看双路原始分榜',
              active: !_fused,
              onTap: () => setState(() => _fused = false),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!_fused)
          Row(
            children: [
              Expanded(
                child: _RankBox(
                  title: 'BM25 关键词榜',
                  rows: const ['#1 文档X (含错误码)', '#2 文档Y', '#3 文档Z'],
                  accent: BaColors.brandAccent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RankBox(
                  title: '向量语义榜',
                  rows: const ['#1 文档Z (语意近)', '#2 文档X (双高!)', '#3 文档W'],
                  accent: BaColors.momoPink,
                ),
              ),
            ],
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BaColors.brandSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: BaColors.brandPrimary),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🏆 Top-1：文档 X（RRF = 1/61 + 1/62 = 0.0325）',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    fontFeatures: BaColors.tabular,
                    color: BaColors.brandPrimary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '第 2 名：文档 Z（1/63 + 1/61 = 0.0322）· 第 3 名：文档 Y（仅单榜 0.0161）',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontFeatures: BaColors.tabular,
                    color: BaColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RankBox extends StatelessWidget {
  final String title;
  final List<String> rows;
  final Color accent;
  const _RankBox({required this.title, required this.rows, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: BaColors.bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BaColors.borderSky),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: accent)),
          const SizedBox(height: 4),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(r, style: const TextStyle(fontSize: 11, color: BaColors.inkPrimary)),
            ),
        ],
      ),
    );
  }
}

/// 14. ReAct 思考 → 行动 → 观察 → 回答闭环演示
class ReactDemo extends StatefulWidget {
  const ReactDemo({super.key});

  @override
  State<ReactDemo> createState() => _ReactDemoState();
}

class _ReactDemoState extends State<ReactDemo> {
  static const _steps = [
    ('Thought', '思考', '用户问深圳明天天气，我没实时数据，必须先调天气工具！'),
    ('Action', '调工具', '调用 get_weather(city="深圳", date="明天")'),
    ('Observation', '看结果', '工具返回：{"temp": "24°C", "weather": "多云微风"}'),
    ('Answer', '给答案', '明天深圳多云微风 24°C，非常适合穿薄外套出门！'),
  ];
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (int i = 0; i < _steps.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 3 ? 5 : 0),
                  child: GestureDetector(
                    onTap: () {
                      BaHaptics.selection();
                      setState(() => _step = i);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _step
                            ? (i == 3 ? BaColors.correct : BaColors.brandPrimary)
                            : BaColors.bgSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: i == _step
                              ? (i == 3 ? BaColors.correct : BaColors.brandPrimary)
                              : BaColors.borderSky,
                        ),
                      ),
                      child: Text(
                        _steps[i].$2,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: i == _step ? Colors.white : BaColors.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: BaColors.bgSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: BaColors.borderSky),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${_steps[_step].$1}：${_steps[_step].$3}',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                    color: BaColors.inkPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DemoChip(
                label: _step == 3 ? '重头看' : '下一步',
                active: false,
                onTap: () => setState(() => _step = (_step + 1) % _steps.length),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 15. MCP Type-C 统一协议 vs 传统 M×N 胶水代码演示
class McpDemo extends StatefulWidget {
  const McpDemo({super.key});

  @override
  State<McpDemo> createState() => _McpDemoState();
}

class _McpDemoState extends State<McpDemo> {
  bool _useMcp = true;
  int _tool = 0;
  static const _tools = ['GitHub Server', 'MySQL Server', '浏览器 Server'];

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
              label: 'MCP 统一协议（M+N）',
              active: _useMcp,
              onTap: () => setState(() => _useMcp = true),
            ),
            DemoChip(
              label: '传统各自对接（M×N）',
              active: !_useMcp,
              activeColor: BaColors.wrong,
              onTap: () => setState(() => _useMcp = false),
            ),
          ],
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BaColors.brandSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BaColors.borderSky),
                ),
                child: const Text(
                  'Cursor / Claude\n自研 Agent',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: BaColors.brandPrimary),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: _useMcp ? BaColors.brandPrimary : BaColors.wrongSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _useMcp ? BaColors.brandPrimary : BaColors.wrong,
                  ),
                ),
                child: Text(
                  _useMcp ? 'MCP\nType-C' : '9 套\n胶水代码',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: _useMcp ? Colors.white : BaColors.wrong,
                  ),
                ),
              ),
            ),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  BaHaptics.selection();
                  setState(() => _tool = (_tool + 1) % _tools.length);
                },
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: BaColors.bgSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: BaColors.borderSky),
                  ),
                  child: Text(
                    '${_tools[_tool]}\n(轻点切换)',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: BaColors.inkPrimary),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _useMcp
              ? '3 个客户端 + 3 个工具 = 只需 6 次适配，插上新 MCP 工具零代码即用！'
              : '每多 1 个新 AI 或新工具都要成倍重写胶水适配代码，极难维护！',
          style: const TextStyle(fontSize: 11.5, color: BaColors.inkSecondary),
        ),
      ],
    );
  }
}

/// 16. LangGraph 有环状态图（含质检失败回退重写）演示
class LangGraphDemo extends StatefulWidget {
  const LangGraphDemo({super.key});

  @override
  State<LangGraphDemo> createState() => _LangGraphDemoState();
}

class _LangGraphDemoState extends State<LangGraphDemo> {
  // 0=规划写码 -> 1=沙箱跑单测(失败!) -> 2=条件边回退重写 -> 3=复测通过 -> 4=交付存档
  int _phase = 0;

  static const _descs = [
    'Node 1 [写代码]：根据 State 写入初版代码，Checkpointer 存档。',
    'Node 2 [跑单测]：报错 KeyError！触发条件边 → 掉头回退到写代码节点！',
    'Node 1 [带报错返工]：读取 State.error 修复边界空值，retry=1。',
    'Node 2 [单测通过 ✅]：条件边判定通过 → 路由去交付节点！',
    'END [完成交付]：全程状态可回放，支持任意节点人工审批挂起！',
  ];

  @override
  Widget build(BuildContext context) {
    final activeNode = switch (_phase) {
      0 || 2 => 0,
      1 || 3 => 1,
      _ => 2,
    };
    final isFail = _phase == 1;
    final isRetry = _phase == 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _GraphBox(
              label: isRetry ? '写代码 (返工)' : '写代码',
              active: activeNode == 0,
              color: isRetry ? BaColors.sparkYellowInk : BaColors.brandPrimary,
              bg: isRetry ? BaColors.sparkYellowSoft : BaColors.brandSoft,
            ),
            Icon(
              isRetry ? Icons.replay_rounded : Icons.arrow_forward_rounded,
              size: 18,
              color: isRetry ? BaColors.sparkYellowInk : BaColors.brandAccent,
            ),
            _GraphBox(
              label: isFail ? '单测 ❌' : (_phase >= 3 ? '单测 ✅' : '沙箱单测'),
              active: activeNode == 1,
              color: isFail
                  ? BaColors.wrong
                  : (_phase >= 3 ? BaColors.correct : BaColors.brandPrimary),
              bg: isFail
                  ? BaColors.wrongSoft
                  : (_phase >= 3 ? BaColors.correctSoft : BaColors.brandSoft),
            ),
            const Icon(Icons.arrow_forward_rounded,
                size: 18, color: BaColors.brandAccent),
            _GraphBox(
              label: '交付完成',
              active: activeNode == 2,
              color: BaColors.correct,
              bg: BaColors.correctSoft,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                _descs[_phase],
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                  color: BaColors.inkPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            DemoChip(
              label: _phase == 4 ? '重新跑' : '走下一步',
              active: false,
              onTap: () {
                setState(() => _phase = (_phase + 1) % _descs.length);
                if (_phase == 1) BaHaptics.quizWrong();
                if (_phase == 3) BaHaptics.quizCorrect();
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _GraphBox extends StatelessWidget {
  final String label;
  final bool active;
  final Color color;
  final Color bg;

  const _GraphBox({
    required this.label,
    required this.active,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? bg : BaColors.bgSurface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: active ? color : BaColors.borderSubtle,
            width: active ? 1.8 : 1.2,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            color: active ? color : BaColors.inkTertiary,
          ),
        ),
      ),
    );
  }
}
