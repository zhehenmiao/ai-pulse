# 智阶 · AI Pulse 后端云服务器部署指南（写给服务器 Agent 直接执行）

> 目标：把本项目后端（FastAPI + SQLite + DeepSeek 助教/模拟面试官）稳定部署到 Linux 云服务器，并对外暴露 HTTP/HTTPS 服务供手机端 Flutter App（Live 模式）随时连接。

---

## 0. 必须上传到服务器的最小目录集合

只需把项目根目录里的以下 4 个部分同步到服务器（例如 `/opt/ai-pulse/`），**不需要**上传 `mobile/`、`mobile_flutter/` 或本地 `.venv/`：

```text
/opt/ai-pulse/
├── backend/
│   ├── app/
│   └── requirements.txt
├── content/
│   └── curriculum.seed.json
├── contracts/
│   └── openapi.yaml
└── deploy/
    ├── Dockerfile
    ├── docker-compose.yml
    ├── .env.example
    └── SERVER_AGENT_DEPLOY.md
```

---

## 1. 方案 A（推荐）：Docker Compose 一键部署

1. 进入部署目录并准备 `.env`：
   ```bash
   cd /opt/ai-pulse/deploy
   cp .env.example .env
   ```
2. 编辑 `/opt/ai-pulse/deploy/.env`，填入真实配置：
   ```env
   LLM_BASE_URL=https://api.deepseek.com/v1
   LLM_API_KEY=<用户的真实 DeepSeek API Key>
   LLM_MODEL=deepseek-chat
   LLM_TIMEOUT_SECONDS=45
   API_PORT=8000
   LEARNING_TIMEZONE=Asia/Shanghai
   JWT_SECRET=<用 openssl rand -hex 32 生成的随机密钥>
   ```
   *(安全要求：`chmod 600 /opt/ai-pulse/deploy/.env`，切勿提交到公开 Git 仓库)*
3. 构建并后台启动：
   ```bash
   cd /opt/ai-pulse/deploy
   docker compose up -d --build
   ```
4. 放行云厂商安全组与系统防火墙的 `8000` 端口（或只放行 `80/443` 走 Nginx 反代）。

---

## 2. 方案 B（无 Docker 备选）：Python 3.12+ 虚拟环境 + systemd 常驻

如果服务器未安装 Docker，直接用原生 Python + systemd 运行：

```bash
cd /opt/ai-pulse/backend
python3 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r requirements.txt
cp ../deploy/.env.example .env
# 编辑 /opt/ai-pulse/backend/.env 填入 LLM_API_KEY 和 JWT_SECRET，执行 chmod 600 .env
```

创建 `/etc/systemd/system/ai-pulse.service`：

```ini
[Unit]
Description=AI Pulse FastAPI Backend (DeepSeek Enabled)
After=network.target

[Service]
Type=simple
WorkingDirectory=/opt/ai-pulse/backend
EnvironmentFile=/opt/ai-pulse/backend/.env
ExecStart=/opt/ai-pulse/backend/.venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8000 --proxy-headers
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
```

启动并设为开机自启：
```bash
sudo systemctl daemon-reload
sudo systemctl enable --now ai-pulse
sudo systemctl status ai-pulse
```

---

## 3. 可选：Nginx 反向代理（如配域名与 HTTPS）

```nginx
server {
    listen 80;
    server_name api.your-domain.com;

    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 90s;
    }
}
```
*(注意 `proxy_read_timeout 90s` 确保 DeepSeek 长回答不被 Nginx 提前掐断；可用 `certbot --nginx` 一键升级 HTTPS)*

---

## 4. 部署后必跑的 3 步验收命令

1. **检查健康状态与 DeepSeek 激活状态**：
   ```bash
   curl -s http://127.0.0.1:8000/api/v1/health
   ```
   **预期输出必须包含**：
   `{"status":"ok","database":"connected","tutor_mode":"live","llm_model":"deepseek-chat","version":"2.0.0"}`
   *(如果看到 `"tutor_mode":"fallback"`，说明 `.env` 里的 `LLM_API_KEY` 没加载成功，请检查 `.env` 路径与重启容器/服务)*

2. **实测 DeepSeek 助教真实问答闭环**：
   ```bash
   TOKEN=$(curl -s -X POST http://127.0.0.1:8000/api/v1/auth/guest \
     -H "Content-Type: application/json" -d '{"device_id":"server-smoke-test"}' \
     | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")

   curl -s -X POST http://127.0.0.1:8000/api/v1/tutor/chat \
     -H "Authorization: Bearer $TOKEN" \
     -H "Content-Type: application/json" \
     -d '{"term_id":"term-grpo","persona":"interviewer","message":"GRPO 不用 Critic 模型，而是同组采样对比均分"}'
   ```
   **预期输出**：`"mode":"live"`，且 `reply` 为 DeepSeek 生成的真实面试官点评与追问！

3. **告知用户手机端连接地址**：
   - 将公网地址（如 `http://<服务器公网IP>:8000` 或 `https://api.your-domain.com`）发给用户；
   - 用户在手机「智阶」App 里打开 **「我的 → Live 真实后端」**，填入该地址，点 **「测试连接 → 保存并切换」** 即可完成全栈上线！

---

## 5. 后续题库热更新方法

以后本地更新了 `content/curriculum.seed.json`：
1. 覆盖服务器上的 `/opt/ai-pulse/content/curriculum.seed.json`；
2. 执行 `docker compose up -d --build`（或 `sudo systemctl restart ai-pulse`）；
3. 后端启动时会自动按 ID 无损更新全部题目和词条，**不会清除已有的 SQLite 用户学习进度、XP 和错题本**。


---

## 6. 后续通过 GitHub 私有仓库拉取更新（推荐）

仓库地址：`https://github.com/zhehenmiao/ai-pulse`（私有仓库，请使用服务器已配置的 SSH Key 或 GitHub Token 拉取）。

- **首次切换为 Git 管理**（保留现有 `.env` 和数据库数据）：
  ```bash
  git clone git@github.com:zhehenmiao/ai-pulse.git /opt/ai-pulse
  # 或 https 方式：git clone https://github.com/zhehenmiao/ai-pulse.git /opt/ai-pulse
  ```
- **以后更新题库或后端代码**（一键同步，不丢失 SQLite 用户进度与 `.env`）：
  ```bash
  cd /opt/ai-pulse
  git pull --ff-only
  # Docker 方式：
  cd deploy && docker compose up -d --build
  # 或仅更新了 content/curriculum.seed.json 时：
  # cd deploy && docker compose restart
  # systemd 方式：
  # sudo systemctl restart ai-pulse
  ```
