# 智阶后端 v2.0

在 PowerShell 7 中从项目根目录运行以下命令。服务面向本机和局域网联调。

```powershell
Set-Location backend
py -3.13 -m venv .venv
& .\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
& .\.venv\Scripts\python.exe -m pytest -v
& .\.venv\Scripts\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

健康接口为 `/api/v1/health`，交互文档为 `/docs`。`/openapi.json` 直接加载共享的 v2.0 契约。

SQLite 默认保存在 `backend/data/aipulse.db`。启动时按 ID 更新 8 个赛道、16 节微课、105 道题和 66 个词条。「余弦相似度」在导入时使用契约允许的「高频」枚举值。每日目标和连胜默认按 `Asia/Shanghai` 计算。

需要自定义配置时，将 `.env.example` 复制为 `.env`。未设置 `JWT_SECRET` 时，服务在 SQLite 内生成并保存签名密钥。未设置 `LLM_API_KEY` 或模型请求失败时，随堂助教与面试官都使用本地资料回答。
