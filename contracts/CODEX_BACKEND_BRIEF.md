# Codex 后端开发交接书（v2.0 · 大厂 AI Agent 实习面试通关版）

> **角色分工**：你（Codex）全权负责 `backend/` 目录；前端已由 Antigravity 在 `mobile/` 中按照同一份 v2.0 契约完成。**请勿修改 `mobile/` 或擅自更改 `contracts/openapi.yaml` 中的字段名**。

## 1. 唯一真相源（Single Source of Truth）
1. **接口契约**：`contracts/openapi.yaml`（v2.0.0）—— 全部路径、Schema、查询参数、状态码必须严格对齐。
2. **种子数据**：`content/curriculum.seed.json`（v2.0.0）—— 内含 **8 大全栈 AI 面试赛道、16 节深度微课、105 道大厂高频面试题、66 个 AI/Agent 专业名词与主流技术栈词条**。后端启动时自动幂等导入 SQLite（按 `id` upsert，绝不覆盖用户已有的进度与错题记录）。

## 2. 技术栈与目录规范
- Python 3.13 + FastAPI + Uvicorn + SQLAlchemy 2.0 + Pydantic v2 + SQLite (`backend/data/aipulse.db`)
- 鉴权：JWT（`PyJWT`）+ 标准库 `hashlib.pbkdf2_hmac` 密码哈希（规避 Python 3.13 下 passlib 兼容坑）
- AI 助教 / 模拟面试官：`httpx` 异步调用 OpenAI 兼容 `/chat/completions` 接口 + 无 Key 智能降级
- 测试：`pytest` + `TestClient`
- CORS：`allow_origins=["*"]`, `allow_methods=["*"]`, `allow_headers=["*"]`

## 3. v2.0 核心业务规则

### 3.1 逐题即时判分 vs 整轮结算
- **`POST /api/v1/quizzes/check`（逐题即时判分）**：
  - 接收 `question_id` 与 `selected_option_id`。
  - 立即返回 `QuizQuestionResult`（`is_correct`, `correct_option_id`, `explanation`, `wrong_hint`, `interview_answer`, `follow_up`）。
  - 注意：**仅作即时校验展示**，不提前标记 `lesson_completed` 或重复发 XP（防止刷分）。
- **`POST /api/v1/quizzes/submit`（整轮交卷结算）**：
  - 接收本轮全部 `answers`、`mode`（`lesson | daily_sprint | mistake_review | role_drill`）和可选 `lesson_id`。
  - 统一计算答对数、正确率、`xp_awarded`（每答对 1 题 +15 XP；`lesson` 首次 `>= 60%` 额外 +`lesson.xp_reward` 并标记 `completed`）、更新 `streak_days` 与 `daily_goal_done`。
  - 答错题自动入库或 `wrong_count += 1`；答对已在错题本的题目则标记 `resolved=True`。
- **`GET /api/v1/quizzes/daily-sprint`（多维筛选刷题）**：
  - 支持 `count`（默认 8）、`track_id`、`role_tag`（如 `算法底层`/`推理部署`/`RAG实战`/`Agent工程`/`系统设计`）、`freq`（`必考`/`高频`/`加分`），优先混入未解决错题。

### 3.2 专业名词与技术栈闪卡词典
- **`GET /api/v1/glossary`**：支持按 `category` 精确筛选与 `q` 模糊搜索（匹配 `term`、`chinese_name`、`one_liner`），并合并返回当前用户的 `mastered` 布尔状态与 `mastered_count`。
- **`POST /api/v1/glossary/{term_id}/master`**：翻转当前用户对该名词的掌握状态，同时在 `GET /api/v1/me/summary` 中准确统计 `mastered_terms_count` 与 `total_terms_count`。

### 3.3 双人格 AI 助教（`tutor` 随堂助教 ↔ `interviewer` 大厂面试官）
- 请求体新增 `persona: "tutor" | "interviewer"` 与可选 `term_id`。
- 环境变量（`.env.example`）：
  ```env
  LLM_BASE_URL=https://api.openai.com/v1
  LLM_API_KEY=
  LLM_MODEL=gpt-4o-mini
  ```
- **当 `persona == "tutor"`**：温柔清晰、善用生活类比、直击误区并给出面试记忆锚点。
- **当 `persona == "interviewer"`**：扮演字节/阿里/Kimi 一线 AI Agent 面试官——先点评用户回答的亮点与漏洞，给出参考得分（如 7/10），再基于当前题目/名词的 `follow_up` 或 `interview_trap` 发起一轮犀利的工程深度追问！
- **无 Key 优雅降级（`mode: "fallback"`）**：绝不抛 500，利用数据库里的 `explanation`、`interview_answer`、`follow_up`、`wrong_option_hints` 或 `glossary` 字段，区分 `tutor` 与 `interviewer` 两种口吻返回有针对性的结构化回复。

## 4. 验收清单
1. 幂等导入 `content/curriculum.seed.json`，确认数据库包含 8 个 tracks、16 节 lessons、105 道 questions、64 个 glossary terms。
2. `pytest -v` 100% 通过（覆盖 health、auth/guest、register 升级、tracks、lesson complete、quiz check 逐题判分、quiz submit 结算与错题闭环、glossary 搜索与 master 翻转、tutor 双人格 fallback 对话）。
3. 启动 `uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload`，验证 `GET /api/v1/health` 返回 `version: "2.0.0"`。
