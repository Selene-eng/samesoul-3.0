# 小同访客隔离：本地启动、部署与验收

## 当前范围

- `app.main:app` 是现有单设备、单主人的私人服务。它只接收直连回环地址且 Host/浏览器 Origin 为回环的请求，拒绝带代理标头的请求。旧个人数据留在原私人数据库，不复制给访客。
- `app.guest_main:app` 是独立的访客服务。它不加载私人数据库、LangGraph、私人模型网关配置、技能或连接器，也不暴露私人 API。两个进程只共享专门的访客 SQLite 文件。访客通过邀请创建独立会话；邀请码和会话令牌只以摘要入库。
- 已有主人账号体系、多主人租户隔离、指定收件人资料卡和家庭空间不是本阶段功能。回环访问并不验证人员身份；**不要在共享操作系统账号上将私人服务当成账户级保护，也不要把私人端口交给代理或隧道**。

## 本机启动

从 `server/` 执行。先启动独立的 OpenAI 兼容对话模型，把 `PERSONAL_GUEST_MODEL` 改为该服务实际可用的模型。隔离聊天不会回退到主聊天模型。请根据模型部署位置调整 URL；远端模型会处理访客或临时输入，不应配置未获授权的处理方。

```sh
export PERSONAL_GUEST_DB="$PWD/guest_sessions.sqlite3"
export PERSONAL_GUEST_PUBLIC_URL=http://127.0.0.1:8001
export PERSONAL_GUEST_MODEL_URL=http://127.0.0.1:11434/v1
export PERSONAL_GUEST_MODEL='替换成实际模型名称'
.venv/bin/python -m uvicorn app.guest_main:app --host 127.0.0.1 --port 8001 --no-proxy-headers &
.venv/bin/python -m uvicorn app.main:app --host 127.0.0.1 --port 8000 --no-proxy-headers
```

Flutter 保持私人后端 `http://127.0.0.1:8000`。打开「聊天 → 分享小同」生成链接，用另外两个浏览器标签分别从原邀请打开；每个标签都建立自己的会话。链接的机密部分在 `#` 之后，不发到网页 GET 或 Referer；访客刷新可重新从原邀请进入，但不会重开旧会话。

## 远程访客部署边界

1. `PERSONAL_GUEST_PUBLIC_URL` 使用独立 HTTPS 域名。入口代理只转发该域名到 `app.guest_main:app`，绝不转发到 `app.main:app`、私人媒体、私有数据库或模型端口。私人端口始终仅直连回环，禁用 Uvicorn 转发头信任；现有 Docker/NAT 或手机直连电脑方案不直接适用。
2. 两进程须使用同一台机器上的同一个访客 SQLite 文件。访客进程不注入私有 `.env`、不挂载私人文件和数据库，不以私人服务身份运行生产工作负载。配置 `PERSONAL_GUEST_MODEL_KEY` 时只给隔离对话模型所需权限。反向代理限制请求体大小与请求速率，不记录 API 请求体或会话头。
3. 邀请支持 1 小时、24 小时或 7 天；每条邀请最多开 12 个会话，每会话最多 16 次模型请求，且最多保留 24 小时。撤回会删除访客会话，模型正在生成的回复在返回前复核，不向已撤回会话返回。已送达的内容不能收回；隔离模型自身的数据保留取决于部署配置。
4. 主人「临时聊天」只使用当前页面的消息，不加载私人历史、工具或 checkpoint；关闭页面不会保留这一会话。旧 `side` 对话接口拒绝新调用，避免旧客户端再次走私人运行时。

## 验收

从 `server/` 执行 `python -m pytest -q tests/test_guest_privacy.py`。自动用例检查两个访客的真实模型调用参数边界（以测试模型代替）、公开应用无私人路由、猜测会话和注入身份字段、邀请到期以及生成途中撤回。公网部署前还须对真实代理和模型复测，向公开域名请求 `/v1/bootstrap`、`/v1/memory/notes`、`/media/` 时必须无法访问。
