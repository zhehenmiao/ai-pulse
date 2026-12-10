<div align="center">

# 蔚蓝智档 · Blue Pulse

**把 AI / Agent 大厂面试备考，变成一场 120Hz 夏莱作战**

[![Release](https://img.shields.io/github/v/release/zhehenmiao/blue-pulse?style=flat-square&color=128AFA&label=Android%20APK)](https://github.com/zhehenmiao/blue-pulse/releases/latest)
[![Flutter](https://img.shields.io/badge/Flutter-120Hz%20Schale%20UI-35C8FF?style=flat-square&logo=flutter&logoColor=white)](./mobile_flutter)
[![FastAPI](https://img.shields.io/badge/Backend-FastAPI%20%2B%20SQLite-14A673?style=flat-square&logo=fastapi&logoColor=white)](./backend)
[![DeepSeek](https://img.shields.io/badge/AI%20Tutor-DeepSeek%20%2B%20BreezeBlue%20TTS-FF4D8D?style=flat-square)](#核心模块)

[📥 下载最新 Android APK](https://github.com/zhehenmiao/blue-pulse/releases/latest) · [📱 界面预览](#界面预览) · [✨ 核心模块](#核心模块) · [🏗️ 项目结构](#项目结构) · [🚀 快速部署](#快速启动)

<br />

<img src="./docs/images/hero_banner.png" alt="蔚蓝智档 Blue Pulse 界面全景封面" width="100%" />

</div>

---

## 📱 界面预览

<div align="center">

| 🏠 夏莱 120Hz 主大厅 | 🗺️ 8 大作战枢纽 | ⚔️ 总力战 · 面试 Boss 战 |
| :---: | :---: | :---: |
| <img src="./docs/images/01_lobby.png" width="240" alt="夏莱主大厅" /> | <img src="./docs/images/02_hub.png" width="240" alt="8 大作战枢纽" /> | <img src="./docs/images/03_total_assault.png" width="240" alt="总力战" /> |

| 🧪 16 组 120Hz 交互实验室 | 💌 夏莱档案招募 · 五连 SSR | 💬 MomoTalk 双人设 AI + 语音 |
| :---: | :---: | :---: |
| <img src="./docs/images/04_interactive_lab.png" width="240" alt="交互实验室" /> | <img src="./docs/images/05_recruit_ssr.png" width="240" alt="五连招募 SSR" /> | <img src="./docs/images/06_momotalk.png" width="240" alt="MomoTalk AI 助教" /> |

</div>

---

## ✨ 项目简介

**蔚蓝智档（Blue Pulse）** 是一款面向大模型与 AI Agent 实习/校招/社招备考的沉浸式移动端学习系统。灵感源自《碧蓝档案》夏莱战术 UI 视觉语言，将枯燥的八股记忆与原理推导重构为 **「大厅执勤 → 关卡三星 → 总力战破盾 → 交互实验室 → 签字招募 → MomoTalk 陪练」** 的高频正反馈闭环。

- **客户端**：Flutter 120Hz 物理弹簧动效 + Android 原生低延迟玻璃按键音（`<5ms`）+ 系统级实况流体云胶囊与锁屏四色进度卡 + 本地离线执勤提醒。
- **服务端**：FastAPI + SQLite + OpenAI 兼容协议（原生支持 DeepSeek V4/R1/V3 及自定义中转）+ BreezeBlue / OpenAI 兼容 TTS 语音合成与云端配置同步。
- **零后端也能开箱即用**：内置完整本地题库、100 条大白话词条与 16 组原理演示，支持 **离线演示 / 联调后端 / 直连 LLM** 三种模式无缝切换。

---

## 🎯 核心模块

| 模块 | 亮点特性 |
| :--- | :--- |
| **🏠 夏莱主大厅 & 每日执勤** | Sensei 等级经验系统、每日 4 项执勤清单（报到 / 闯关 / 总力战 / 免费单抽）、4 槽位本地相册自定义大厅壁纸、全勤青辉石补给 |
| **🗺️ 8 大作战枢纽 & 主线 31 关** | 涵盖 **100 条核心 AI/Agent 词条**（Area 1~8 共 31 关），`Normal` 认知闯关 + `Hard` 易混辨析双模式，三星通关盖章 |
| **⚔️ 总力战 · 大厂面试 Boss 战** | **4 位面试官 Boss**（LLM 底层 / Agent 架构 / 推理部署 / RAG 评测）· **105 道高频真题** · 5 档难度限时破盾计分冲白金杯 |
| **🧪 学园交流会 · 16 组交互实验室** | 120Hz 可动手调参的底层原理可视化演示（Tokenizer、Attention、KV Cache、LoRA、HNSW、ReAct Loop、MCP 等），搭配「一句话白话 + 生活类比 + 易混辨析」 |
| **📚 剧情精讲 · 8 大核心赛道** | 16 节体系化精讲微课 + 随堂测验，串联从 Transformer 底层到 Multi-Agent 生产工程全链路 |
| **💌 夏莱档案招募（SSR 蓝转粉）** | 完整 4 阶段抽卡演出（蓝光信封 → 手写签字板 → **蓝转粉逆转彩蛋** → 3D 翻牌），三大自选特选池 + 10 抽硬保底；**重复抽中自动权重置顶，学完点击即消卡** |
| **💬 MomoTalk 双人设 AI + 语音** | 一键切换 **温柔助教（粉）** 与 **大厂压力面试官（蓝）**，上下文感知当前词条/错题，支持 **BreezeBlue / 自定义 TTS 语音朗读** |
| **🎧 夏莱随身听 & 原生音效** | 纯本地多选导入学习 BGM 歌单（支持大厅/总力战/招募场景自动平滑切歌、TTS 语音闪避与锁屏媒控）；原生合成 8 套 `<5ms` 清脆玻璃按键音（支持单槽或 `.zip` 音效皮肤包一键替换） |
| **☁️ 全机型实况胶囊 & 在线更新** | 适配 Android 16 实况胶囊与全机型四色进度卡、离线定时执勤提醒；内置 GitHub Releases 版本检测与国内加速一键原位无损升级 |

---

## 📥 下载体验（Android）

前往 [**Releases 页面**](https://github.com/zhehenmiao/blue-pulse/releases/latest) 直接下载安装最新的 `BluePulse-v2.2.0-android-arm64.apk`（已安装旧版本也可在 App 内「设置 → 软件版本与在线更新」一键无损升级）：

- 最低支持：Android 8.0+（推荐 Android 13+，高刷屏体验 120Hz 动效）
- 如需启用 **AI 随堂助教 / 语音朗读**：在 App 内进入 **「设置 / 个人档案」** 填入 DeepSeek 或兼容 API Key（及可选 TTS 接口），支持一键同步到自建后端。

---

## 🏗️ 项目结构

```text
blue-pulse/
├── mobile_flutter/       # Flutter 120Hz Android/Web 客户端（含 Kotlin 原生音效、流体云与离线提醒通道）
│   ├── lib/
│   │   ├── screens/      # 主大厅 / 作战枢纽 / 31关主线 / 总力战 / 交互实验 / 剧情微课 / 招募 / 设置
│   │   ├── widgets/      # 夏莱战术组件、16组原理交互演示、完整抽卡演出、MomoTalk 面板
│   │   ├── providers/    # Riverpod 状态管理（关卡进度、加权待学队列、TTS、音效与主题）
│   │   └── theme/        # 碧蓝档案夏莱设计 Token
│   └── android/          # BaSoundEngine.kt（<5ms 玻璃音效）、流体云通道、全彩光环图标
├── backend/              # FastAPI + SQLAlchemy 2.0 + SQLite 后端服务
├── content/              # 种子课程与核心词条题库数据
├── contracts/            # OpenAPI 契约与接口规范
└── deploy/               # 云服务器部署脚本与环境变量模板
```

---

## 🚀 快速启动

### 1. 启动后端（FastAPI）

```bash
cd backend
cp .env.example .env
# 在 .env 中按需配置 OPENAI_API_KEY / OPENAI_BASE_URL / OPENAI_MODEL（支持 DeepSeek）
python -m venv .venv
# Windows: .venv\Scripts\activate  |  macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

### 2. 运行或打包 Flutter 客户端

```bash
cd mobile_flutter
flutter pub get

# 本地调试运行
flutter run

# 打包 Android Release APK
flutter build apk --release
# 输出位置：build/app/outputs/flutter-apk/app-release.apk
```

---

## 🔒 隐私与配置说明

- 仓库内 **不包含任何真实 API Key 或个人服务器信息**；所有密钥均由用户在本地 `.env` 或 App 内加密/本地存储配置。
- `mobile_flutter` 支持离线运行大部分核心学习模块（词条闯关、16 组交互实验、剧情微课、本地抽卡与总力战刷题），仅 AI 实时追问与云端同步需要网络连接。
