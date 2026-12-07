# 智阶 · AI Pulse（双 Agent 协同开发版）

一款面向中文学习者的体系化 AI 互动学习手机 App，核心闭环为：**5 分钟互动微课 → 随堂测验与深度解析 → 上下文感知的 AI 随堂助教**。

## 协作分工（Monorepo 领地隔离）

| 目录 | 负责方 | 内容 |
| :--- | :--- | :--- |
| `contracts/` | 共同遵循（唯一真相源） | `openapi.yaml`（REST API 契约）与 `CODEX_BACKEND_BRIEF.md`（给 Codex 的后端任务书） |
| `content/` | 共享种子课程 | `curriculum.seed.json`（5 大 AI 赛道、10 节完整微课、30 道多场景测验题） |
| `mobile/` | **Antigravity（前端）** | React Native (Expo Router + TypeScript)，支持 Mock / Live 双模式与手机扫码真机预览 |
| `backend/` | **Codex（后端）** | Python 3.13 + FastAPI + SQLAlchemy 2.0 + SQLite + OpenAI 兼容 AI 随堂助教 |

## 快速启动前端（支持零后端 Mock 演示）

```powershell
cd mobile
npx expo start --web   # 浏览器手机视口预览
npx expo start         # 手机安装 Expo Go 扫码真机预览
```

## 与 Codex 后端联调

1. 把 `contracts/CODEX_BACKEND_BRIEF.md` 交给 Codex，按契约生成 `backend/`。
2. 启动后端服务：
   ```powershell
   cd backend
   uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
   ```
3. 打开手机 App 的 **「我的 → 前后端联调面板」**，填入本机地址（Web 用 `http://localhost:8000`，真机用电脑局域网 IP 如 `http://192.168.x.x:8000`），点击 **测试连接** 后切换为 **Live 真实后端** 即可全栈联调。
