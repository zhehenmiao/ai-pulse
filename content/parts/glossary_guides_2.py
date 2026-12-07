# -*- coding: utf-8 -*-
"""词典富文本人话精讲（2/3）：推理与部署 (10) + RAG 与检索 (10) = 20 词"""

GLOSSARY_GUIDES_2 = {
    # ==================== 3. 推理与部署 (10) ====================
    "term-prefill-decode": {
        "plain_one_liner": "大模型回复你分截然不同的两步：先“一口气读完你发的所有字（Prefill）”，再“一个字一个字往外吐答案（Decode）”。",
        "analogy_title": "一口气扫完考卷 vs 一笔一画写作文",
        "analogy": "**Prefill（预填充）**像考试拿到试卷，一眼并行把 2000 字题干全读进脑子——这一步拼的是**显卡算力（Compute-Bound）**，决定你等多久看到第一个字；**Decode（解码）**像动笔一个字接一个字往外写——每写 1 个字都要把整本大脑权重从显存搬一遍，拼的是**显存带宽（Memory-Bound）**！",
        "example_title": "为什么大厂推理集群要把 Prefill 和 Decode 拆开部署（PD 分离）？",
        "example_steps": [
            "用户发来一篇 1 万字长文：Prefill 瞬间吃满 GPU 算力，耗时 1.5 秒吐出第 1 个字。",
            "进入 Decode 吐字期：每生成 1 个新字只算 1 个向量，GPU 算力其实闲着 90%，全在等搬运权重和 KV Cache。",
            "如果长文本 Prefill 和正在吐字的 Decode 混在同一张卡上，新来一个长请求就会把别的用户正在流式吐字的节奏卡顿一下！",
            "所以高并发大厂用 **PD 分离**：算力卡专职 Prefill，大带宽卡专职 Decode，两边互不打架。"
        ],
        "flow_nodes": [
            {"label": "Prefill 读题期", "detail": "整段输入并行算完并存 KV", "tag": "算力瓶颈"},
            {"label": "吐出第 1 个字", "detail": "决定用户等待体感 TTFT", "tag": "首字延迟"},
            {"label": "Decode 逐字吐", "detail": "每步只算 1 个新 Token", "tag": "带宽瓶颈"},
            {"label": "PD 分离 / Chunked", "detail": "长题切块或分机避免卡顿", "tag": "高并发"},
        ],
        "compare": {
            "other_term": "Compute-Bound vs Memory-Bound",
            "this_point": "**Prefill（Compute-Bound）**：矩阵×矩阵，GPU 算力吃满，提速靠更强 Tensor Core。",
            "other_point": "**Decode（Memory-Bound）**：向量×矩阵，瓶颈全在显存读取速度，提速靠 Batch 并发、量化和投机采样。",
            "takeaway": "这是推理部署面试的“总纲”：几乎所有优化技术（KV Cache、GQA、AWQ、Continuous Batching、投机采样）都是冲着解决这两阶段瓶颈来的！"
        },
        "formula_decode": "「Arithmetic Intensity（算术强度）」= 计算量 ÷ 读写显存字节数。Prefill 算术强度高，Decode 极低，所以 Decode 加大 Batch Size 能一次读取权重顺便服务几十个用户，吞吐暴涨！",
    },
    "term-kv-cache": {
        "plain_one_liner": "把之前已经算过的历史字特征（K 和 V）存进显存小本本，每吐一个新字只算最新这一个，不用每次从头重算整篇文章。",
        "analogy_title": "做连续应用题把前面算好的草稿贴桌上",
        "analogy": "假如你写到第 500 个字，没有 KV Cache 就等于每写 1 个新字都要把前面 499 个字重新从头算一遍，越写越慢；有了 **KV Cache**，前面 499 个字的 K/V 草稿全贴在桌上，写第 500 个字时只需算第 500 个字的 Q/K/V，再对照桌上的草稿就行！",
        "example_title": "算一次 7B 模型单条对话的 KV Cache 有多吃显存",
        "example_steps": [
            "开缓存后，每生成 1 个新字的计算量从 O(N²) 骤降到 O(N)，速度直接起飞。",
            "但天下没有免费午餐：**它是典型的“用显存换时间”**。",
            "上下文一长（比如 32K）且同时来 100 个用户并发，光是存这 100 份 KV 草稿就能把 80GB 显存瞬间塞爆！",
            "正因如此，才逼出了 **GQA/MLA（缩小单份草稿）** 和 **PagedAttention（像操作系统分页一样精细管草稿）**。"
        ],
        "flow_nodes": [
            {"label": "历史 Token K/V", "detail": "算完一次永久锁在显存", "tag": "复用"},
            {"label": "新生成 1 个字", "detail": "只投影当前这 1 个词", "tag": "O(1) 投影"},
            {"label": "拼接查历史表", "detail": "新 Q 扫描全部已缓存 K/V", "tag": "避免重算"},
            {"label": "追加进 Cache", "detail": "供下一个字继续复用", "tag": "循环"},
        ],
        "compare": {
            "other_term": "为什么不缓存 Q（Query）？",
            "this_point": "历史每个字的 **K 和 V** 在后面生成新字时都会被反复查阅，必须缓存。",
            "other_point": "历史字的 **Q** 只在生成它自己那一刻用过一次，往后再也没人需要它，存了纯浪费显存！",
            "takeaway": "记住必考追问：**为什么只存 K、V 不存 Q？**——因为未来新字只需要拿“自己的 Q”去查“所有老字的 K 和 V”。"
        },
        "formula_decode": "单条请求 KV Cache 显存估算：`2(K和V) × 层数 × KV头数 × 头维度 × 序列长度 × 每数占字节(BF16=2B)`，记住这个乘法公式面试手算显存秒杀一片！",
        "demo_type": "kv_cache",
    },
    "term-paged-attention": {
        "plain_one_liner": "借用电脑操作系统的“虚拟内存分页”思路，把大模型显存切成一个个整齐小格子按需分配，再也不怕长短请求把显存切碎浪费。",
        "analogy_title": "把电影院“包整排”改成“按人头见缝插针选座”",
        "analogy": "以前每来一个用户，系统因为不知道他要聊多少字，只能提前给他**硬占一整块连续 4096 长度的显存**，结果他只问了 30 个字，剩下 99% 全白白空着！**PagedAttention** 像把大显存切成固定大小的 16 字小块（Block），聊满 1 块再领下 1 块，物理上不用挨着，靠一张“页表”串起来，显存利用率瞬间从不到 40% 飙到 **96%+**！",
        "example_title": "PagedAttention 顺带送了一个神级外挂：共享前缀！",
        "example_steps": [
            "假设 100 个用户都在用同一个 2000 字的系统提示词（System Prompt）。",
            "以前显存里要重复存 100 份一模一样的 2000 字 KV Cache。",
            "有了页表后，100 个用户的页表前面全都**指向同一批物理显存块**（写时复制 Copy-on-Write）！",
            "后面各自不同的提问再单独领新块，显存省了一大截，这就是 **Prefix Caching** 的底座。"
        ],
        "flow_nodes": [
            {"label": "显存切固定小块", "detail": "每块只存 16 个 Token 的 KV", "tag": "KV Block"},
            {"label": "逻辑连续 / 物理打散", "detail": "页表记录映射，无需大块连续", "tag": "零碎片"},
            {"label": "按需动态领块", "detail": "聊到哪领到哪，用完即回收", "tag": "省 60% 显存"},
            {"label": "多请求共享前缀块", "detail": "相同 System Prompt 只存一份", "tag": "CoW 复用"},
        ],
        "compare": {
            "other_term": "传统连续显存预分配",
            "this_point": "几乎消除内部碎片（预留过多）与外部碎片（空隙拼不起来），同等显卡并发吞吐翻 2~4 倍。",
            "other_point": "必须按最大可能长度连续预留，往往 60%~80% 显存都在干瞪眼浪费。",
            "takeaway": "它是 vLLM 一战成名的核心发明，面试答出**「类 OS 虚拟内存分页 + 消除内外碎片 + 前缀块共享」**直接满分。"
        },
        "formula_decode": "「Copy-on-Write（写时复制）」人话版：大家共用同一页公共笔记时只读不复制，只有当某个人要在那一页末尾追加自己独有的新字时，才单独复制一页给他写。",
        "demo_type": "paged_attention",
    },
    "term-continuous-batching": {
        "plain_one_liner": "把原本“全班写完卷子才能交下一批”的死板批处理，改成“流水线插队”——谁答完立刻走人、新请求马上顶上空位。",
        "analogy_title": "餐厅拼桌翻台 vs 包场等最后一桌吃完",
        "analogy": "传统 **Static Batching** 像 4 个客人在同一桌吃饭，A 客人 3 分钟吃完、D 客人要吃 1 小时，A 的空位必须白等 57 分钟直到 D 吃完才能翻台！**Continuous Batching（迭代级调度）**每吐 1 个字就检查一次：只要 A 吐出结束符立刻清走，下一毫秒马上把排队的新客人 E 塞进空位一起算！",
        "example_title": "看看吞吐量为什么能直接暴涨 5~10 倍",
        "example_steps": [
            "请求 1 只回复 20 个字，请求 2 要写一篇 1500 字长代码。",
            "在第 20 步解码结束时，调度器看到请求 1 吐出 `<EOS>` 结束符，立刻释放它的显存块。",
            "第 21 步不等请求 2 写完，马上把队列里的请求 3 插进当前 Batch 一起算。",
            "GPU 永远保持满载运转，短请求的平均排队等待时间暴跌。"
        ],
        "flow_nodes": [
            {"label": "每步解码结束检查", "detail": "调度粒度细化到单 Token", "tag": "Iteration-level"},
            {"label": "完成请求立刻退出", "detail": "吐出 EOS 马上释放显存块", "tag": "零空等"},
            {"label": "排队新请求秒插队", "detail": "立刻填补空槽位合批计算", "tag": "高吞吐"},
            {"label": "配合 Chunked Prefill", "detail": "长输入切块穿插不卡顿", "tag": "稳延迟"},
        ],
        "compare": {
            "other_term": "Static Batching（静态批处理）",
            "this_point": "单 Token 级别动态进出，彻底解决“长尾请求拖死整批”的问题。",
            "other_point": "必须凑齐一批、按最长的那个请求补零对齐，短请求全在干等浪费算力。",
            "takeaway": "vLLM / SGLang / TensorRT-LLM 三大引擎的标配基石：**Continuous Batching + PagedAttention** 双剑合璧。"
        },
        "formula_decode": "「Chunked Prefill（分块预填充）」是它的黄金搭档：把新插队的 1 万字长请求切成 512 字小块，分几步穿插进正在吐字的 Batch 里算，不让别人卡顿。",
    },
    "term-ttft-tpot": {
        "plain_one_liner": "衡量大模型快不快的两个最核心秒表：**TTFT** 是“等多久蹦出第一个字”，**TPOT** 是“后面每个字吐得多快”。",
        "analogy_title": "点菜的上菜速度 vs 吃饭的节奏",
        "analogy": "你去饭馆点菜：**TTFT（首字延迟）**是下单后等多久端上第一道菜（太久你会焦躁想走人）；**TPOT（每字生成耗时）**是后面一道道菜端上来的节奏（一般快过人眼阅读速度 30~50ms/字 就感觉行云流水）。",
        "example_title": "遇到线上延迟飙高，怎么按指标精准甩锅/定位？",
        "example_steps": [
            "总耗时拆解非常简单：`总延迟 = TTFT + TPOT × 生成字数`。",
            "**现象 A：TTFT 慢（转圈 5 秒才出第一个字）** → 问题出在 **Prefill 阶段**！检查是不是 Prompt 太长、没命中 Prompt Cache、或者排队太长。",
            "**现象 B：首字很快，但后面像便秘一样一秒蹦 2 个字（TPOT 慢）** → 问题出在 **Decode 带宽阶段**！检查是不是 Batch 塞太满、显存带宽顶满、或者需要上量化/投机采样。",
            "线上监控一定要看 **P95 / P99**（最慢那 5%/1% 用户的惨痛体验），别只看平均值！"
        ],
        "flow_nodes": [
            {"label": "用户发送请求", "detail": "计时开始", "tag": "t = 0"},
            {"label": "蹦出第 1 个字", "detail": "受输入长度与排队影响", "tag": "TTFT"},
            {"label": "持续流式吐字", "detail": "每字耗时 ≈ 1 / Tokens/s", "tag": "TPOT"},
            {"label": "完整输出结束", "detail": "总耗时 = TTFT + TPOT×N", "tag": "E2E"},
        ],
        "compare": {
            "other_term": "单用户延迟（TTFT/TPOT） vs 系统总吞吐（Throughput）",
            "this_point": "**降低延迟**希望 Batch 小一点、每张卡少挤几个人，单人体验极速。",
            "other_point": "**拉高吞吐（省钱）**希望 Batch 越大越好，但挤太满会让每个人的 TPOT 变慢。",
            "takeaway": "大厂部署最核心的权衡（SLA）：在满足“TTFT < 1.5s 且 TPOT < 40ms”的体验红线下，尽可能拉高单卡总吞吐量！"
        },
        "formula_decode": "每秒吐字速度（Tokens/s）就是 `1000 / TPOT(ms)`。比如 `TPOT = 25ms` 就是每秒吐 40 个 Token，读起来丝滑得像开了倍速。",
    },
    "term-quantization": {
        "plain_one_liner": "把原本用 16 位高精度小数存的模型权重，聪明地压缩成 8 位或 4 位小整数，显存直接砍半甚至砍到 1/4，还能加速吐字！",
        "analogy_title": "把无损 RAW 照片压成肉眼无差别的精致 JPG",
        "analogy": "原版 16 位（BF16）权重像一张 50MB 的相机 RAW 原图，细节拉满但太大搬不动；**量化（AWQ / GPTQ / FP8）**像找准人眼敏感的重点区域保留清晰度、把不敏感的细节压成 4-bit/8-bit，体积缩到 1/4，吐字搬运速度直接翻 2~3 倍，回答质量几乎看不出差别！",
        "example_title": "手算 7B 模型的显存瘦身魔术（面试必考题）",
        "example_steps": [
            "**BF16 / FP16（2 字节/参数）**：7B × 2B ≈ **14 GB** 显存。",
            "**INT8 / FP8（1 字节/参数）**：7B × 1B ≈ **7 GB** 显存（H100/4090 原生支持 FP8，几乎零精度损失！）。",
            "**INT4（AWQ / GPTQ，0.5 字节/参数）**：7B × 0.5B ≈ **3.5 GB** 显存（单张轻薄游戏本都能流畅跑！）。",
            "**AWQ 的精妙之处**：发现权重里只有约 **1% 的关键通道（Salient Weights）**对精度影响极大，通过放缩保护这 1% 重点权重，4-bit 也能几乎不掉点！"
        ],
        "flow_nodes": [
            {"label": "FP16 / BF16 原权重", "detail": "每参数 2 字节，体积庞大", "tag": "100% 显存"},
            {"label": "识别 1% 关键权重", "detail": "AWQ 校准激活值重点保护", "tag": "保精度"},
            {"label": "压缩至 FP8 / INT4", "detail": "显存减半或压缩至 1/4", "tag": "W4A16 / FP8"},
            {"label": "带宽压力骤降", "detail": "Decode 吐字提速 2~3 倍", "tag": "省卡加速"},
        ],
        "compare": {
            "other_term": "AWQ vs GPTQ vs FP8",
            "this_point": "**AWQ** 校准极快、泛化更稳，是 4-bit 生产部署首选；**FP8** 在 H100 等新卡上原生硬件加速且近乎无损。",
            "other_point": "**GPTQ** 靠二阶海森矩阵逐列补误差，校准较慢且偶尔对校准集过拟合。",
            "takeaway": "记住符号含义：`W4A16` = 权重（Weight）压到 4-bit 省显存与带宽，激活（Activation）保持 16-bit 保计算精度。"
        },
        "formula_decode": "为什么 4-bit 量化能加速吐字？因为 Decode 阶段瓶颈是**从显存搬运权重**，权重体积变成 1/4，同样带宽下搬运时间直接缩到 1/4！",
    },
    "term-speculative-decoding": {
        "plain_one_liner": "让一个飞快的“小草稿模型”先一口气猜出 4~5 个字，再让“大权威模型”一次性并行批改作业——猜对的全收下，猜错的当场改，数学上 100% 无损却快 2~3 倍！",
        "analogy_title": "实习生先飞速起草 5 句话，总监扫一眼批量打勾",
        "analogy": "如果每个字都让忙得要死的大模型总监亲自慢慢写，太慢了；而大模型其实**读 5 个字验卷的速度和写 1 个字几乎一样快**（并行验证！）。于是派一个极快的小模型先连猜 5 个字，总监一眼并行审核：前 4 个全对直接过关，只改第 5 个——1 步赚了 4 个字的进度！",
        "example_title": "看一轮投机采样怎么做到“提速又绝对不掉质量”",
        "example_steps": [
            "上下文是 `def quick_sort(`，小草稿模型 5 毫秒连猜 4 个字：`arr` `):` `if` `len`。",
            "把这 4 个候选词打包一次性送进大模型并行打分（只消耗 1 次 Decode 显存读取！）。",
            "大模型用**拒绝采样数学规则**逐个核对：前 3 个全通过，第 4 个大模型更想写 `not`，当场修正为 `not` 并丢弃后面的猜测。",
            "这 1 轮大模型只跑了 1 步，却一口气产出 4 个**和纯大模型输出概率分布 100% 严格等价**的词！"
        ],
        "flow_nodes": [
            {"label": "小模型飞速起草", "detail": "低成本连猜 K=4~5 个词", "tag": "Draft"},
            {"label": "大模型并行验卷", "detail": "1 次前向同时审 K 个词", "tag": "Verify"},
            {"label": "通过全收 / 错位修正", "detail": "保证分布与大模型严格一致", "tag": "100% 无损"},
            {"label": "单步吐出多字", "detail": "代码/模板场景提速 2~3×", "tag": "提速"},
        ],
        "compare": {
            "other_term": "量化加速（AWQ / FP8）",
            "this_point": "**投机采样**在数学分布上 **100% 无损**，代码补全、固定格式输出等好猜的场景提速最猛。",
            "other_point": "**量化**会轻微改变模型权重，但同时能省显存；两者可以**叠加使用**！",
            "takeaway": "高阶加分项：现在主流还用 **EAGLE / Medusa**（直接在大模型尾部挂轻量预测头，连单独的小模型都省了！）。"
        },
        "formula_decode": "「无损保证」靠的是修改后的拒绝采样：如果小模型给某词的概率 ≤ 大模型概率就直接接受；如果高估了，就按 `p_big / p_small` 的概率接受，拒掉则从差值分布里补抽一个词。",
        "demo_type": "speculative",
    },
    "term-vllm": {
        "plain_one_liner": "目前开源界最火的大模型高并发部署引擎，靠 PagedAttention + Continuous Batching 把显卡吞吐直接拉满，装上就能暴露标准 OpenAI 接口。",
        "analogy_title": "把原始跑车发动机装进 F1 赛车底盘",
        "analogy": "直接用 HuggingFace `transformers` 跑线上服务，就像拿裸发动机拖拉机拉客，来 5 个并发就卡死；**vLLM** 给它配上了分页显存管理、流水线插队调度和量化算子，同一张卡能扛住几十上百并发，而且对外直接提供 `/v1/chat/completions` 接口，无缝替换 OpenAI！",
        "example_title": "大厂面试聊 vLLM 部署上线最常考的 4 个实操点",
        "example_steps": [
            "**OpenAI 协议无缝兼容**：一行命令启动服务，业务代码只需把 `base_url` 换成本地 vLLM 地址。",
            "**核心参数调优**：`--gpu-memory-utilization` 控制预留给 KV Cache 的显存比例（通常 0.85~0.9），`--tensor-parallel-size` 配多卡张量并行。",
            "**开启自动前缀缓存**：`--enable-prefix-caching` 让共用同一个大 System Prompt 的所有 Agent 请求秒级首字响应！",
            "**配合 Chunked Prefill**：防止偶尔来一个 3 万字长文档把其他正在聊天的用户卡顿。"
        ],
        "flow_nodes": [
            {"label": "OpenAI 兼容网关", "detail": "无缝对接所有 Agent 框架", "tag": "API"},
            {"label": "Continuous Batching", "detail": "请求动态进出零空等", "tag": "调度"},
            {"label": "PagedAttention", "detail": "显存分页接近零浪费", "tag": "显存"},
            {"label": "Prefix Caching / 量化", "detail": "前缀复用 + AWQ/FP8 提速", "tag": "极限吞吐"},
        ],
        "compare": {
            "other_term": "Ollama vs vLLM",
            "this_point": "**vLLM** 面向**生产服务器高并发**，强在吞吐、分页显存和多卡张量并行。",
            "other_point": "**Ollama** 面向**个人电脑本地单人玩模型**，开箱最简单但高并发调度能力远不如 vLLM。",
            "takeaway": "面试千万别说“线上高并发我们用 Ollama 扛”！个人本地用 Ollama，线上生产选 **vLLM / SGLang / TensorRT-LLM**。"
        },
        "formula_decode": "「Tensor Parallelism（张量并行 TP）」人话版：模型太大一张卡塞不下，就把每一层的矩阵横着/竖着劈开分给 2 张或 4 张卡同时算，算完高速 NVLink 拼起来。",
    },
    "term-sglang": {
        "plain_one_liner": "专为多轮对话、复杂 Agent 循环和 JSON 结构化输出打造的新一代超快推理引擎，王牌杀招是把所有前缀缓存组织成一棵自动复用的“前缀树”。",
        "analogy_title": "把无数条对话的共同开头合并成“公交主干道”",
        "analogy": "Agent 跑一次任务要调 10 轮模型，每轮前面 90% 的上下文和系统提示词几乎全一样！**SGLang 的 RadixAttention** 把这些历史 KV Cache 存成一棵**基数树（Radix Tree）**：新请求一进来，只要开头任何一段和树里某条分支重合，直接零计算秒复用，连多条分支共享同一篇文档的 Tree-of-Thought 都能自动命中！",
        "example_title": "为什么很多 Agent 团队从 vLLM 转向或并行使用 SGLang？",
        "example_steps": [
            "**RadixAttention（基数树前缀缓存）**：不仅支持全局 System Prompt，还天然支持多轮对话、Few-shot 样例、多分支推理的树状 KV 复用，LRU 自动淘汰冷门分支。",
            "**压缩有限状态机（Zero-Overhead Structured Output）**：强制模型输出严格 JSON Schema 时，通过提前预计算语法跳转表跳过确定性字符（如 `{\"name\": \"`），比传统逐字掩码快几倍！",
            "**原生友好 DeepSeek / MoE**：在 MLA、FP8 和 PD 分离上迭代极快，是 DeepSeek 官方推荐推理框架之一。"
        ],
        "flow_nodes": [
            {"label": "多轮 / 多分支请求", "detail": "大量共享前缀与系统提示", "tag": "Agent 场景"},
            {"label": "Radix Tree 前缀树", "detail": "自动匹配最长公共历史 KV", "tag": "RadixAttention"},
            {"label": "LRU 淘汰冷分支", "detail": "显存紧张时只清最久未用叶节点", "tag": "高命中"},
            {"label": "极速受限 JSON 解码", "detail": "XGrammar/FSM 零出错出 JSON", "tag": "结构化"},
        ],
        "compare": {
            "other_term": "vLLM vs SGLang",
            "this_point": "**SGLang** 在复杂 Agent 多轮前缀树复用、强制 JSON 结构化解码以及新架构跟进上极其凶猛。",
            "other_point": "**vLLM** 生态最成熟、文档与社区最全、兼容模型最广，企业稳妥兜底首选。",
            "takeaway": "面试能同时说出 vLLM（PagedAttention）和 SGLang（RadixAttention + 压缩 FSM 结构化解码），直接凸显一线实战视野！"
        },
        "formula_decode": "「Radix Tree（压缩前缀树）」人话版：把像 `abc1`、`abc2` 这样共同前缀 `abc` 压成一条共享树干，只在分叉处建叶子，找共同前缀极快且最省空间。",
    },
    "term-token-economics": {
        "plain_one_liner": "给 AI 应用算账省钱的工程体系：不该用昂贵大模型的地方绝不硬用，靠“路由分级 + 缓存复用 + 上下文瘦身”把账单砍掉 70% 以上。",
        "analogy_title": "公司派活别让首席架构师去贴快递单",
        "analogy": "如果用户只是问“你好”或做个简单分类，你每次都调最贵的旗舰推理模型，账单几天就爆！**Token Economics（AI FinOps）** 像聪明的前台调度：简单活派便宜飞快的轻量小模型（成本 1/20），高频重复问题直接走语义缓存（成本 0），只有真难题才请旗舰大模型出马！",
        "example_title": "大厂线上压低 80% Token 账单的 5 板斧",
        "example_steps": [
            "**模型分级路由（Model Routing）**：意图分类/摘要/简单抽取走 7B 或 Mini 模型；复杂规划/代码生成再路由给旗舰模型。",
            "**Prompt Caching 吃满折扣**：把不变的 System Prompt 和工具说明书严格固定放最前面（别把当前秒级时间戳插在开头破坏缓存！），输入费立省 50%~90%。",
            "**语义缓存（Semantic Cache）**：高频相似问题直接从缓存返回，0 Token 消耗。",
            "**上下文裁剪 & 工具输出截断**：禁止把工具返回的 5 万字原始网页直接塞进对话历史，先提炼摘要再留存。",
            "**单次任务 Token 熔断预算**：给 Agent 设最大步数与 Token 上限，防止死循环一晚上烧掉几千块！"
        ],
        "flow_nodes": [
            {"label": "语义缓存拦截", "detail": "高频同义问题 0 成本直出", "tag": "省 100%"},
            {"label": "难度路由分级", "detail": "简单走小模型 / 难题走旗舰", "tag": "省 70%"},
            {"label": "前缀稳定命中缓存", "detail": "固定 System + Tools 在最前", "tag": "省 50%~90%"},
            {"label": "步数与预算熔断", "detail": "防 Agent 死循环账单爆炸", "tag": "兜底"},
        ],
        "compare": {
            "other_term": "只调单一旗舰模型",
            "this_point": "在核心指标几乎不降的前提下，把单次任务成本压到 1/5~1/10，且平均延迟大幅降低。",
            "other_point": "开发省事但上线一放量立刻被账单和慢响应劝退。",
            "takeaway": "面试系统设计题主动聊 **Token 账单优化 + Prompt Cache 别放动态时间戳**，面试官绝对眼前一亮！"
        },
        "formula_decode": "注意计费规律：通常 **Output（输出）Token 单价是 Input（输入）的 3~5 倍**，所以控制无意义的啰嗦废话、精简 CoT 长度极其省钱！",
    },

    # ==================== 4. RAG 与检索 (10) ====================
    "term-rag": {
        "plain_one_liner": "别让大模型闭卷硬背，而是让它“开卷考试”——先从你的知识库翻出最相关的几页资料，再照着资料总结回答。",
        "analogy_title": "闭卷考试 vs 带精准书签的开卷考试",
        "analogy": "纯大模型像闭卷考：最新公司制度它没学过，冷门报错它记混了就会编；**基础 RAG** 像先翻目录找到相关 3 页再作答；而 **Agentic RAG** 更像学霸考开卷——翻完第一页觉得信息不够，还会自己换关键词再翻一轮、交叉核对后再下结论！",
        "example_title": "一条企业问答请求怎么走完现代高阶 RAG 流水线",
        "example_steps": [
            "**离线建库**：把公司 PDF/Wiki 清洗切块（Chunking），同时建关键词倒排索引（BM25）和语义向量索引（Embedding）。",
            "**线上检索**：把用户口语问题改写清晰，同时做关键词 + 语义双路粗排捞出 Top-50 候选片段。",
            "**精排聚焦**：用 Cross-Encoder Reranker 逐一细读打分，精选最准的 Top-5。",
            "**带引用生成**：把 Top-5 喂给 LLM，要求逐句附 `[1][2]` 引用来源；如果资料里压根没写就诚实拒答。"
        ],
        "flow_nodes": [
            {"label": "问题改写 / 路由", "detail": "补全指代、拆分复杂多跳问题", "tag": "Query"},
            {"label": "混合双路召回", "detail": "BM25 精准词 + 向量语义并行捞", "tag": "Recall"},
            {"label": "Reranker 精排", "detail": "Top-50 细读挑出最准 Top-5", "tag": "Precision"},
            {"label": "引用生成 / 自检", "detail": "不够准就触发 Agentic 二次查", "tag": "Grounded"},
        ],
        "compare": {
            "other_term": "Naive RAG vs Agentic RAG",
            "this_point": "**Agentic RAG** 遇到检索结果不相关时能**自我反思、换词重搜、多跳查表**，大幅解决复杂问题查不准的痛点。",
            "other_point": "**Naive RAG** 是一条死板单行道（搜一次 → 塞进去 → 答完拉倒），搜偏了后面必答错。",
            "takeaway": "记住 RAG 排查铁律：答案错了先看**检索召回了什么**——80% 的 RAG 烂结果都是“资料根本没找对”，而不是模型笨！"
        },
        "formula_decode": "「Groundedness（有据可依）」就是要求模型说出的每一条事实都能回溯到检索出的原文段落，彻底治好胡编。",
    },
    "term-embedding": {
        "plain_one_liner": "把一段文字翻译成一串几百到几千维的“语义坐标数字”，意思越接近的两句话，它们在空间里的坐标点挨得越近。",
        "analogy_title": "给所有知识点发一张“语义 GPS 经纬度”",
        "analogy": "电脑看不懂“电脑卡顿”和“PC 掉帧”字面完全不同却是一个意思。**Embedding 模型（Bi-Encoder）**像 GPS 定位器：把每句话算成一组坐标，于是“电脑卡顿”和“PC 掉帧”被标在同一个小区里，“红烧肉做法”则被标在十万八千里外！",
        "example_title": "为什么它搜起来极快，却抓不住某些精准词？",
        "example_steps": [
            "离线阶段：提前把 100 万条文档各自单独算好 1024 维坐标，存进向量库。",
            "线上提问时：只需把用户问题算 1 次坐标，再找离它最近的坐标点，**毫秒级搜完百万文档**！",
            "但它的软肋也很明显：因为问题和文档是“各自闭门算完坐标”的（没逐字交互），遇到精确错误码 `ERR_5042` 或专有名词缩写时，语义向量经常分不清差异！",
            "所以实战必须搭配 **BM25 关键词检索** 做混合双打，再交 **Cross-Encoder** 精排。"
        ],
        "flow_nodes": [
            {"label": "输入文本片段", "detail": "一段文档或用户提问", "tag": "Text"},
            {"label": "Bi-Encoder 独立编码", "detail": "问题与文档分别转成向量", "tag": "可离线预算"},
            {"label": "落入高维语义空间", "detail": "同义表达自动聚成一团", "tag": "语义坐标"},
            {"label": "近邻搜索 Top-K", "detail": "毫秒级捞出语义相近候选", "tag": "极速召回"},
        ],
        "compare": {
            "other_term": "Bi-Encoder（Embedding） vs Cross-Encoder（Reranker）",
            "this_point": "**Bi-Encoder** 各自独立编码、可提前存库，速度极快，专门做**粗排召回**。",
            "other_point": "**Cross-Encoder** 把问题和文档拼一起深度逐词交叉看，精度高但慢，专门做 **Top-50 精排**。",
            "takeaway": "选型必知：切记**检索时的 Embedding 模型必须和建库时完全一致**，换模型必须全量重算向量！"
        },
        "formula_decode": "主流模型（如 BGE-M3、text-embedding-3）支持 **Matryoshka（俄罗斯套娃维度）**，可以直接截取前 256/512 维存库，体积省一半而精度几乎不掉。",
    },
    "term-cosine-similarity": {
        "plain_one_liner": "只看两个语义箭头的“朝向夹角”而不受文章长短影响——方向越一致越接近 1，说明意思越像。",
        "analogy_title": "两根指路箭头，只看指得是不是同一个方向",
        "analogy": "假设句子 A 写了 10 个字讲“人工智能”，句子 B 写了 100 字反复讲“人工智能”。如果量箭头终点距离（欧氏距离），一长一短会离得很远；**余弦相似度**只量两根箭头的**夹角**——只要方向都指向“AI”，夹角为 0°、相似度就是满分 `1.0`！",
        "example_title": "3 个直觉分数区间一眼读懂",
        "example_steps": [
            "**接近 1.0（夹角 0°）**：意思高度一致（如“怎么装 Flutter” vs “Flutter 安装教程”）。",
            "**接近 0.0（夹角 90°）**：八竿子打不着（如“KV Cache 原理” vs “番茄炒蛋加不加糖”）。",
            "**接近 -1.0（夹角 180°）**：语义完全相反。",
            "工程小优化：把向量提前做 L2 归一化（长度全变成 1）后，算余弦相似度直接退化成超快的**点积乘法**！"
        ],
        "flow_nodes": [
            {"label": "两条文本向量", "detail": "Embedding 得到的语义箭头", "tag": "u, v"},
            {"label": "忽略长度看夹角", "detail": "不受文档字数长短干扰", "tag": "方向一致"},
            {"label": "归一化转点积", "detail": "||u||=||v||=1 时直接点乘", "tag": "SIMD 加速"},
            {"label": "输出 [-1, 1] 得分", "detail": "越接近 1 越相似", "tag": "排序依据"},
        ],
        "compare": {
            "other_term": "余弦相似度 vs 欧氏距离（L2）",
            "this_point": "余弦相似度对向量长度不敏感，最适合文本语义检索。",
            "other_point": "欧氏距离看绝对坐标直线距离；但当向量全部做完 L2 归一化后，两者的排序结果其实**完全等价**！",
            "takeaway": "千万别死设一个跨模型通用的“相似度 > 0.8 才算相关”阈值——不同 Embedding 模型的分数分布区间完全不同，必须按自家模型校准！"
        },
        "formula_decode": "公式 `(u · v) / (||u|| · ||v||)` 人话版：分子是两个向量点积，分母是除以各自长度把箭杆统一缩成 1 米长，纯粹留下夹角余弦值 `cos θ`。",
    },
    "term-hnsw": {
        "plain_one_liner": "向量数据库最常用的极速索引：把百万条向量建成“高铁 → 地铁 → 步行”多层跳表路网，几毫秒精准定位最像的文档。",
        "analogy_title": "跨城找一家小面馆：先坐高铁、再换地铁、最后步行",
        "analogy": "100 万条文档如果一条条算相似度（暴力全扫），太慢了！**HNSW** 建了一张分层导航图：**顶层是高铁站**（节点极少，一跳跨越半个中国快速锁到目标城市），**中层是地铁**（跳进目标区），**底层是街道**（所有点都在，走几步精准停在面馆门口）！",
        "example_title": "调优 HNSW 必懂的 3 个旋钮参数",
        "example_steps": [
            "**`M`（每个点连几条邻居边）**：路网越密越准，但占的内存也越大（常用 16~32）。",
            "**`efConstruction`（建图时多认真找邻居）**：建库更慢但图质量更高，一次建好长期受益。",
            "**`efSearch`（查询时探路的候选宽度）**：线上可动态调！调大召回率更高（98%+），调小查询更快。",
            "代价：HNSW 极其吃**纯内存（RAM）**，且删除/频繁更新大量数据时图结构容易退化需要定期整理。"
        ],
        "flow_nodes": [
            {"label": "顶层高速稀疏图", "detail": "超大跨度快速靠近目标区", "tag": "高铁"},
            {"label": "中层区域导航图", "detail": "逐步缩小搜索半径", "tag": "地铁"},
            {"label": "底层全量精密图", "detail": "近邻精搜锁定 Top-K", "tag": "步行"},
            {"label": "毫秒级近似最近邻", "detail": "95%~99% 召回 + 极低延迟", "tag": "ANN"},
        ],
        "compare": {
            "other_term": "HNSW vs IVF（倒排聚簇索引）",
            "this_point": "**HNSW** 查询速度极快、高召回率，是千万级以内在线业务首选，但最吃内存。",
            "other_point": "**IVF / DiskANN** 更省内存、可压磁盘（PQ 压缩），适合十亿级超大规模低成本检索。",
            "takeaway": "一句话选型：预算够追极速低延迟选 **HNSW**；数据大到内存塞不下选 **IVF-PQ / DiskANN**。"
        },
        "formula_decode": "「ANN（Approximate Nearest Neighbor）」就是“近似最近邻”：放弃 100% 暴力扫描，换取 98% 准确率 + 快几百倍的速度，工程上血赚。",
        "demo_type": "hnsw",
    },
    "term-chunking": {
        "plain_one_liner": "把一整本大文档合理切成一小段一小段喂给检索库；高阶玩法是“搜的时候用小块精确定位，喂给模型时展开成大段看全上下文”。",
        "analogy_title": "查词典用“关键词目录条”，看书时翻开“整页正文”",
        "analogy": "切块是一对天然矛盾：**切太小**，语义残缺（只剩半句话看不懂）；**切太大**，一段里混了 5 个主题，向量变糊搜不准！**Small-to-Big（父子索引）**完美破局：索引时用 200 字小块（子块）精准命中，一旦命中就把包含它的 1000 字完整章节（父块）一并递给大模型！",
        "example_title": "怎么切文档才不会把代码、表格或问答拦腰斩断？",
        "example_steps": [
            "**别傻傻按固定 500 字硬切**：一刀劈在 Markdown 表格或代码块中间，直接废掉！",
            "**结构感知切分**：优先按 `# 标题` → 段落 `\n\n` → 句号递归切，表格单独成块并保留表头。",
            "**加 10%~15% 重叠区（Overlap）**：上下块衔接处多留两句，避免关键主语刚好落在上一块结尾。",
            "**Contextual Retrieval（上下文前缀增强）**：给每个小块开头补一句“本文档是《2026 报销制度》- 差旅住宿章节”，消灭断章取义！"
        ],
        "flow_nodes": [
            {"label": "原始 PDF / Wiki", "detail": "先做版面解析还原表格标题", "tag": "ETL"},
            {"label": "切小块建精准索引", "detail": "200~300 字高纯度向量", "tag": "Child Chunk"},
            {"label": "命中后映射父段落", "detail": "取出完整 800~1200 字语境", "tag": "Parent Chunk"},
            {"label": "完整证据送给 LLM", "detail": "既搜得准又看得全", "tag": "Small-to-Big"},
        ],
        "compare": {
            "other_term": "固定字数硬切 vs Small-to-Big + 结构切分",
            "this_point": "Small-to-Big 兼得“小块高检索精度”与“大块完整上下文”，是企业 RAG 提分最猛的招之一。",
            "other_point": "固定字数硬切经常切碎表格、丢失主语，导致检索和生成双双掉分。",
            "takeaway": "记住 RAG 界名言：**Garbage in, garbage out**——文档解析和切块质量往往比换更贵的模型提分更明显！"
        },
        "formula_decode": "「Parent Document Retriever」就是 Small-to-Big 的标准工程名字：子块存向量库，元数据里记着 `parent_id`，命中后按 ID 去文档库取完整父块。",
    },
    "term-bm25": {
        "plain_one_liner": "搜索引擎用了几十年的经典“关键词精准匹配算法”：看词有没有出现、出现多罕见、以及文章是不是太长水分大。",
        "analogy_title": "按词条精确查书后索引，罕见专有名词一查一个准",
        "analogy": "向量检索像靠“感觉意会”，但当你搜一个具体工单号 `ORDER_99821`、报错码 `CUDA_OOM` 或某个特定人名时，感觉不靠谱！**BM25** 像严谨的图书索引员：死抠字面精确命中，而且懂“的/了/是”到处都有不值钱，`CUDA_OOM` 全库只有 3 篇出现含金量超高！",
        "example_title": "BM25 打分背后的 3 条生活常识",
        "example_steps": [
            "**IDF（越稀罕越值钱）**：搜「vLLM 配置报错」，「配置」满大街都是权重低，「vLLM」很罕见权重拉满！",
            "**TF 饱和（别靠水词刷分）**：一篇文章里「vLLM」出现 5 次比 1 次强，但出现 500 次不会比 5 次强 100 倍（边际递减封顶）。",
            "**文档长度归一化**：1 万字长文里顺嘴提了 1 次，含金量远不如 100 字短文里提了 1 次。",
            "短板：完全不懂同义词——你搜「显卡爆了」，它找不到只写了「显存不足 OOM」的文章，所以要和向量检索组队！"
        ],
        "flow_nodes": [
            {"label": "查询分词拆关键词", "detail": "精准保留型号/代码/专名词", "tag": "Tokenize"},
            {"label": "查倒排索引表", "detail": "瞬间定位含该词的文档列表", "tag": "Inverted Index"},
            {"label": "TF 饱和 × IDF 稀缺度", "detail": "奖励罕见词、防止堆砌刷分", "tag": "BM25 打分"},
            {"label": "长度归一化出榜", "detail": "输出精准词法 Top-K", "tag": "精确命中"},
        ],
        "compare": {
            "other_term": "BM25（稀疏词法） vs Embedding（稠密语义）",
            "this_point": "**BM25** 死咬字面精准词（错误码、型号、SKU、函数名），零幻觉且极快。",
            "other_point": "**Embedding** 懂同义改写和口语意会，但对冷门型号/数字编号经常瞎蒙。",
            "takeaway": "大厂真实 RAG 几乎从不单用向量检索，一定是 **BM25 + 向量检索 = Hybrid Search**！"
        },
        "formula_decode": "BM25 两个经典参数：`k1`（默认 1.2~1.5）控制词频多快封顶；`b`（默认 0.75）控制对超长文档的惩罚力度。",
    },
    "term-hybrid-search": {
        "plain_one_liner": "把“BM25 关键词精准查”和“向量语义理解查”两条路同时跑，再用 **RRF 算法**把两边榜单公平合并，兼得精确与懂人话！",
        "analogy_title": "两位考官各自排座次，按名次折算总榜",
        "analogy": "BM25 打出的分可能是 `18.6`，向量余弦打出的分是 `0.78`，两个分数量纲完全不同，直接相加会乱套！**RRF（倒数排名融合）**聪明到极点——**不管原始分数，只看名次**：每条文档拿 `1 / (60 + 名次)`，两边都排靠前的文档得分叠加，稳稳冲上总榜第一！",
        "example_title": "算一遍 RRF 怎么把最佳文档推上 Top-1",
        "example_steps": [
            "用户问「H100 跑 vLLM 报 KV Cache OOM 怎么调？」",
            "**BM25 榜**：文档 X（精准含 `H100 + vLLM + OOM`）排第 1，文档 Y 排第 8。",
            "**向量榜**：文档 Z（语义近）排第 1，文档 X 排第 2。",
            "**RRF 合算**：文档 X 拿 `1/61 + 1/62 = 0.0325`（双榜通吃稳拿第一！），而只在单榜冒头的文档只有约 `0.016`，自动排到后面。"
        ],
        "flow_nodes": [
            {"label": "同一 Query 双路并发", "detail": "BM25 与向量检索同时出发", "tag": "并行"},
            {"label": "各自产出 Top-50 榜", "detail": "词法精准 + 语义理解互补", "tag": "双榜"},
            {"label": "RRF 倒数名次融合", "detail": "∑ 1/(60+rank) 无需调分数权重", "tag": "无量纲"},
            {"label": "送入 Reranker 精排", "detail": "挑出终极 Top-5 送给 LLM", "tag": "最优解"},
        ],
        "compare": {
            "other_term": "纯向量单路检索",
            "this_point": "在专有名词、代码报错、口语模糊提问上全场景稳健，工程落地性价比最高。",
            "other_point": "遇到具体型号、接口名、人名或数字编号时召回率断崖下跌。",
            "takeaway": "记住 RRF 公式 `score = ∑ 1 / (k + rank)`（常数 `k` 通常取 `60`），平滑压低异常第一名，零调参即好用！"
        },
        "formula_decode": "为什么 RRF 要加常数 `k = 60`？如果不加，第 1 名 `1/1=1.0` 和第 2 名 `1/2=0.5` 差距太大；加上 60 后变成 `1/61` vs `1/62`，更看重“双路都认可”的综合稳定性。",
        "demo_type": "hybrid_rrf",
    },
    "term-reranker": {
        "plain_one_liner": "检索流水线的“终审精排裁判”：把粗排捞出的 50 篇候选逐一和问题拼在一起仔细对照阅读，把最能直接答出问题的 5 篇挑到最前面。",
        "analogy_title": "HR 初筛简历 50 份 → 业务主管逐字精读挑 5 位进面试",
        "analogy": "粗排（BM25 + Embedding）像 HR 快速扫关键词和标签，10 毫秒从 100 万份里挑 50 份；**Reranker（Cross-Encoder）**像业务主管把岗位需求和这 50 份简历逐份摊开**逐字交叉比对**，虽然慢一点（几十毫秒），但能一眼识破“字面很像其实答非所问”的干扰文档！",
        "example_title": "为什么粗排 + 精排两阶段架构是工业界铁律？",
        "example_steps": [
            "只用粗排（Bi-Encoder）：快，但问题和文档从未面对面逐词交互，经常把“提到了同样名词但答错主题”的段子排进 Top-3。",
            "全库直接用 Reranker：准，但 100 万篇逐一拼接送进 Transformer 要算好几分钟，根本不能上线。",
            "**黄金漏斗**：先粗排 10ms 捞出 Top-50 → 再用 BGE-Reranker / Cohere Rerank 50ms 精排挑 Top-5！",
            "顺带还能砍掉塞给 LLM 的垃圾上下文，既**涨准确率**又**省 LLM Token 费**。"
        ],
        "flow_nodes": [
            {"label": "粗排候选 Top-50", "detail": "Hybrid + RRF 快速捞出", "tag": "广撒网"},
            {"label": "拼接 [Query, Doc]", "detail": "问题与候选段合并输入", "tag": "Cross-Encoder"},
            {"label": "全层自注意力细读", "detail": "逐字交叉核对真正相关性", "tag": "高精度"},
            {"label": "截取精华 Top-5", "detail": "干净精准喂给大模型作答", "tag": "提准省钱"},
        ],
        "compare": {
            "other_term": "Embedding（Bi-Encoder）",
            "this_point": "Cross-Encoder 让问题词和文档词在每层 Attention 深度交互，相关性判断碾压向量点积。",
            "other_point": "Bi-Encoder 把整段压成单个向量，细节交互信息在压缩时已经丢了不少。",
            "takeaway": "RAG 优化性价比排行榜第一名：如果你还没加 Reranker，加上它通常能让检索 Top-5 命中率直接暴涨 10%~20%！"
        },
        "formula_decode": "「MRR / NDCG」是衡量 Reranker 排得好不好的核心指标：正确答案排在第 1 名拿满分，排在第 5 名得分打折，越靠前分越高。",
    },
    "term-hyde": {
        "plain_one_liner": "用户问得太口语太短搜不到专业文档？先让大模型“脑补一段像模像样的假设答案（HyDE）”或把问题改写清晰，再拿去搜知识库！",
        "analogy_title": "先画一张“通缉令草图”再去人群里按图索骥",
        "analogy": "用户问“显卡老爆怎么办？”，而知识库里写的是“调整 PagedAttention 显存利用率与启用 AWQ 量化”——一个大白话问句、一篇专业陈述句，语义距离隔得老远！**HyDE** 让模型先按常识写一段“假想的标准回答”（虽然可能有细节幻觉，但里面充满了专业术语），拿这段“假答案”去向量库搜，一下就能精准撞上真正的专业文档！",
        "example_title": "多轮对话里更常用的「查询改写（Query Rewriting）」",
        "example_steps": [
            "第 1 轮用户问：「Qwen-2.5 和 Llama-3 哪个中文好？」",
            "第 2 轮用户追问：「**它**的 7B 版本怎么量化部署？」——直接拿“它”去搜知识库必搜偏！",
            "**Query Rewriting** 先结合历史把问题改写成独立完整句：「Qwen-2.5-7B 如何进行 AWQ/FP8 量化部署？」。",
            "如果是复杂对比问题，还可以用 **Multi-Query / 子问题拆解** 拆成 3 个精准小问题并行搜！"
        ],
        "flow_nodes": [
            {"label": "模糊/残缺原问句", "detail": "含指代词或过度口语化", "tag": "Raw Query"},
            {"label": "指代消解 / 假设回答", "detail": "改写清晰或生成 HyDE 草稿", "tag": "Query 增强"},
            {"label": "拿增强文本去检索", "detail": "语域对齐专业文档库", "tag": "拉高召回"},
            {"label": "扔掉草稿用真文档答", "detail": "严禁直接拿 HyDE 假答案回答", "tag": "防幻觉"},
        ],
        "compare": {
            "other_term": "直接拿原问句检索",
            "this_point": "极大幅改善口语提问、多轮指代（“它/上面那个”）和专业术语鸿沟。",
            "other_point": "省 1 次小模型改写耗时（延迟更低），适合用户问句本身就很规范的场景。",
            "takeaway": "使用 HyDE 切记一条铁律：假设文档**只用来做检索桥梁**，最终生成答案时必须把它扔掉，只准用搜回来的真实文档！"
        },
        "formula_decode": "本质是消除「Query-Document Gap（问句与答案文档之间的表述分布鸿沟）」，用“答案搜答案”比“问句搜答案”在向量空间近得多。",
    },
    "term-graphrag": {
        "plain_one_liner": "把散落文档里的人物、模块、依赖关系提前抽成一张“知识关系网（知识图谱）”，专治普通 RAG 搞不定的“跨多文档全局总结与多跳推理”。",
        "analogy_title": "侦探墙上的红线关系图 vs 翻单页笔录",
        "analogy": "普通 RAG 像从 1000 页笔录里翻出最像的 5 页——问“张三几点到的”很准，但问“这 100 份财报里哪些子公司存在隐蔽关联交易？”就彻底瞎了！**GraphRAG** 像侦探把所有人物、公司、事件用红线连成一张关系网并划分社区摘要，顺着红线跳两三步就能一眼看穿全局脉络！",
        "example_title": "微软 GraphRAG 的核心思路（离线建图 + 社区摘要）",
        "example_steps": [
            "**实体关系抽取**：离线用 LLM 扫过全库文档，抽出 `(主体, 关系, 客体)` 三元组（如 `(服务A, 依赖, Redis集群B)`）。",
            "**社区聚类与层级摘要**：用 Leiden 算法把紧密相连的节点聚成多个主题社区，提前生成每个社区的高层综述。",
            "**局部多跳查（Local Search）**：问具体实体影响链时，顺着图边往外扩 2 跳精准抓关联。",
            "**全局综述查（Global Search）**：问全库宏观趋势时，直接汇总各社区摘要（Map-Reduce），普通向量检索根本做不到！"
        ],
        "flow_nodes": [
            {"label": "抽取实体与关系", "detail": "构建 (实体A - 关系 -> 实体B)", "tag": "KG"},
            {"label": "社区划分 + 预摘要", "detail": "高层主题提前提炼成综述", "tag": "Community"},
            {"label": "顺图多跳 / 全局聚合", "detail": "突破单次 Top-5 碎片视野", "tag": "多跳推理"},
            {"label": "高成本权衡", "detail": "建库 Token 贵，按需选用", "tag": "理性选型"},
        ],
        "compare": {
            "other_term": "标准 Hybrid RAG",
            "this_point": "**GraphRAG** 擅长全局总结、跨文档多跳关联（如代码仓调用链、金融风控、法律卷宗），但建图和更新成本极高。",
            "other_point": "**标准 RAG** 便宜、快、增删文档秒级生效，能解决 90% 的常规企业知识问答。",
            "takeaway": "面试千万别把 GraphRAG 当万能银弹！先答清它的适用场景（全局综述 + 多跳关系），再主动指出建库成本高、实体消歧难、动态更新慢的工程代价。"
        },
        "formula_decode": "「多跳推理（Multi-hop Reasoning）」就是答案不在同一段落里：A 文档说“项目 X 用技术 Y”，B 文档说“技术 Y 负责人是 Z”，必须两步跳接才能答出“项目 X 找谁”。",
    },
}
