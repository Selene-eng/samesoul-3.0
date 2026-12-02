# Samesoul 3.0 生产全栈仓库

基于 **Flutter（跨端客户端）+ Python FastAPI + LangGraph（五维 Agent 编排与 Sentinel 门禁）+ PostgreSQL/pgvector + Redis** 的 Samesoul 3.0 全栈生产代码库。

## 目录结构

```text
samesoul3.0/
├── docker-compose.yml        # PostgreSQL (pgvector) + Redis + FastAPI 后端一键编排
├── server/                   # Python FastAPI + LangGraph 后端服务
│   ├── app/
│   │   ├── main.py           # FastAPI 入口、CORS、生命周期初始化
│   │   ├── core/             # 配置管理与 SQLAlchemy 数据库层（默认 SQLite 零配置直跑，切 ENV 即连 PostgreSQL）
│   │   ├── models/           # ORM 实体（用户画像、对话、记忆文件夹、门禁单、承诺账本、定时任务、猜你想要、影音库）
│   │   ├── schemas/          # Pydantic API 契约（完整五维输入 / 四维输出 Trace 结构）
│   │   ├── agent/            # LangGraph StateGraph 编排图 + 范围锁工具集 + Sentinel 门禁中断
│   │   ├── services/         # 范围锁 RAG 检索、定时推送调度器、生图/生视频服务
│   │   └── api/              # REST + SSE 流式对话接口 (/v1/*)
│   └── tests/                # Pytest 端到端接口与 LangGraph 编排测试
└── client/                   # 从原型平滑演进的 Flutter 生产客户端
    └── lib/
        ├── core/config/      # 后端网关地址配置（默认 http://127.0.0.1:8000）
        ├── core/network/     # 跨端 HTTP GET/POST 客户端（Web fetch + Mobile/Desktop dart:io）
        ├── core/agent/       # 优先调用 FastAPI + LangGraph 后端，断网平滑降级
        ├── core/state/       # 后端状态水合 (/v1/bootstrap) 与实时双向同步
        └── features/         # 聊天、猜你想要、今日简报与门禁、任务与目标、记忆与影音库、家庭与硬件商城
```

## 快速启动

### 1. 启动 Python FastAPI + LangGraph 后端
```bash
cd server
uv venv .venv && source .venv/bin/activate
uv pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```
打开 Swagger 接口文档：`http://127.0.0.1:8000/docs`

### 2. 运行后端自动化测试
```bash
cd server
.venv/bin/pytest -v
```

### 3. 启动 Flutter 客户端
```bash
cd client
flutter run -d chrome
```
在客户端「小同（我的）→ Agent 模型与输入输出引擎」中可实时切换 **后端服务地址（默认 `http://127.0.0.1:8000`）** 以及云端大模型 API Key（豆包火山方舟 / DeepSeek / OpenAI / Gemini）。

### 4. Docker Compose 生产编排（PostgreSQL pgvector + Redis + FastAPI）
```bash
docker compose up -d --build
```
