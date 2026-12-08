# Samesoul 3.0 功能对齐记录

日期：2026-12-08。目标项目：`/Users/samesoul/.gemini/antigravity/scratch/samesoul3.0`。
参考项目：`/Users/samesoul/local/Desktop/samesoul2.0/samesoul-djh2`。

本轮先在目标项目当前工作文件的副本上开发并验证。2026-12-08 写权限开放后，补丁已核对原文件哈希并应用到目标项目，保留其原有开发改动；修改前文件已备份。GitHub 源码推送与 Pages 前端发布属于后续发布步骤，不能等同于 FastAPI 后端上线。

## 八项功能现状

| 功能 | 本轮改动 | 尚未完成或未验证 |
| --- | --- | --- |
| Samesoul记忆 | 增加持久化的记忆/参考历史开关；让 Agent 的历史装配、偏好注入、RAG 检索、记忆写工具、后台提取遵循开关；无痕旁聊不再注入个人长期记忆；搜索、置顶和批量归档；移除检索器中硬编码健康数据与活跃空间兜底 | 仍是 3.0 的 SQLAlchemy 记忆存储，没有迁移旧版完整 Qdrant/Redis 候选与维护流水线；不声称完成 Memory Graph、全量治理或到期策略 |
| 唤醒 | 保存开关及自定义唤醒词；匹配转写文本开头的唤醒词，保留连说的问题；避免句中提到词语误触发 | 仅文本匹配，不是持续麦克风监听；旧版 Rokid 音频流、VAD、ASR、唤醒后问答与恢复监听尚未迁移或真机验证 |
| 声纹识别 | 增加旧版服务桥接，支持真实就绪状态、档案列表、登记、识别、改名、替换样本与删除；登记及重录需明确授权；家庭按钮进入档案管理，不再点击即宣称激活 | 需要旧版语音服务地址、账号授权、模型、存储及校准就绪；当前只有模拟上游的接口契约测试，没有真实声纹模型或设备验收；未迁移两段录音比对页面 |
| 记忆相册 | 创建/修改/删除相册；上传、查看原件、编辑说明、搜索、置顶和删除；按日期分组的时间线、日期范围筛选、手动分类与分类计数；批量分类/移动；分页继续加载；确认照片说明后创建或更新关联记忆；删除照片或相册时归档来源记忆；上传幂等与图片内容校验 | 暂支持 JPG/PNG/WebP、单文件 20 MB；没有接入视觉索引、自动分类、自动命名、EXIF 日期提取或照片语义自动提取 |
| 录音手记 | 主动麦克风录音为 PCM WAV；导入 WAV；持久保存、回听、编辑、搜索及分页加载；失败保留待上传数据；离开前台或切换功能时停止录音；可调用真实旧版 ASR，并人工校对；确认后存入 Samesoul记忆，更新复用关联条目，删除源录音归档其关联记忆 | 实际麦克风、移动端录音与播放还需真机检查；暂支持 PCM WAV，未迁移长录音异步整理、说话人分段、后台录音或更多音频格式 |
| Sameidol | 已检索旧版源码中的同名模块，暂未定位；已向用户确认含义 | 待明确入口与具体功能；未擅自把专家或数字分身当作 Sameidol 实现 |
| 家庭组 | 修正声纹入口的本地假激活路径，保留既有家庭页面 | 现有家庭成员、邀请、共享提醒与授权开关仍含演示/本地状态；没有完成真实多账号家庭组、邀请接受、双方授权、成员移除及共享数据隔离，不能宣称已具备这些能力 |
| Agent能力 | 记忆授权与无痕模式进入 Agent 真实输入/工具执行路径；录音核对内容可供后续记忆检索；回归验证既有工具、技能、视频、地图、飞书及云电脑测试 | 未证明连接器实时授权、真实对外操作或远程云电脑完成；没有扩展到通用多租户 Agent 平台 |

## 实现入口

- 客户端“记忆”顶部的“记忆设置与相册”，以及“小同”页的“记忆·相册·语音”分组。
- “记忆 → 随身记录”改为读取实际保存的录音，替换原有固定录音列表及其伪声纹处理文案。
- 客户端主要新增文件：`client/lib/features/personal/`、`client/lib/core/network/personal_api.dart`。
- 服务端主要新增文件：`server/app/api/personal_routes.py`、`server/app/models/personal.py`、`server/app/services/personal_features.py`、`server/app/services/legacy_voice.py`。

## 第二批相册功能（2026-12-08）

- “时间线”按照片日期从新到旧分组；编辑照片时可手动填写有效的 YYYY-MM-DD 日期，留空则使用上传日期（UTC）。时间线不被置顶打乱，“置顶优先”可切回原有排序。没有自动读取 EXIF 或推测拍摄时间。
- 日期筛选包含起止两天，可叠加相册、标题/说明检索和分类。分类计数对应当前相册、检索及日期范围，不随已选分类隐藏其它类别。
- 勾选照片后可批量分类或移动到已有相册，一次最多 100 张；遇到已删除照片、错误目标相册或混入录音时整批拒绝，不产生部分成功。
- 照片和录音每次加载 20 条，显示当前数量并可继续加载。下一页失败保留已显示内容，可重试。
- 先编辑照片说明，再点击“核对并存入记忆”。用户可修改待保存文字，确认后写入个人记忆；重复操作更新同一条关联记忆。关闭记忆时拒绝写入，生成向量期间关闭也会回滚本次写入。照片仍标注未视觉索引。

## 数据和运行边界

- 首次启动时用已有 `Base.metadata.create_all` 创建新增表，不改动旧项目的 MySQL/Qdrant 数据。照片分类及日期放在独立的 `personal_photo_details` 表，已有素材记录不需要增加列，缺少扩展数据的旧照片仍显示为未分类。
- 素材默认存入 `server/private_assets`，通过本机接口读取，不进入公开 `/media` 静态目录。此目录已忽略提交。
- 目前后端仍使用 `default_user`；新增个人接口限制本机访问，尚不支持手机经 LAN 连接后的账号隔离。移动端正式使用前需接入真实登录及用户归属检查。
- 记忆关闭不会删除已有内容；聊天历史开关控制是否注入模型，不删除原始聊天记录。
- 删除录音或照片会移除原文件及元数据，并将该素材生成的关联记忆归档；删除相册同时处理其中照片的关联记忆。独立聊天记录不受影响。
- “已保存”和“已转写”分开显示；照片明确保留未索引状态；未接通语音服务时不生成伪转写或伪身份。

## 配置和启动

安装 `server/requirements.txt` 中新增的 Pillow 依赖，并在 `client` 中运行 `flutter pub get`。麦克风权限说明已加入 Android/iOS 工程。

如需沿用旧版声纹和 ASR，在 **3.0 服务端本地配置** 中填写：

```dotenv
LEGACY_VOICE_BASE_URL=http://127.0.0.1:8088
LEGACY_VOICE_TOKEN=<旧版当前账号的有效登录令牌，不包含Bearer前缀>
```

令牌不发给 Flutter，不放进 Git；桥接只允许本机 HTTP 或 HTTPS，并拒绝重定向。

Web 默认后端仍是 `http://127.0.0.1:8000`；可以使用 `--dart-define=SAMESOUL_API_BASE_URL=<后端地址>` 构建。离线回归命令：

```bash
server/.venv/bin/python scripts/test_offline.py
cd client
flutter analyze --no-pub
flutter test --no-pub
flutter build web --no-pub
```

## 验证记录

最终验证结果见交付目录的 `validation.json`。

- 覆盖数据库重新读取、上传幂等与冲突、无效图片、原件删除、ASR 失败保留、转写类型检查、录音关联记忆的确认/开关/更新/删除。
- 新增时间线排序、置顶切换、分页不重复、分类计数、有效/无效日期、旧照片兼容、批量整理原子性、移动保留原图、照片关联记忆与删除归档测试。
- 新增客户端翻页失败重试、批量分类和移动、记忆保存前核对、无效日期不提交，以及 1.8 倍字体相册布局测试。
- 覆盖关闭记忆后 Agent trace 不含个人资料或历史、模型执行途中关闭记忆不再保存提取内容、无痕检索隔离。
- 覆盖声纹服务真实 ready 字段、授权失效、旧版 HTTP 契约、改名及重录授权。
- 客户端覆盖记忆开关保存失败不假成功、服务未就绪不能登记声纹、WAV 格式、手机宽度和 1.8 倍系统字体布局。
- 上一批曾在 Chrome 打开构建产物并进入新增记忆相册页，确认入口和断连提示；这不代表本批新增的分类、时间线已经过浏览器实测。本批通过 Flutter 交互测试验证，未进行完整浏览器 API 联调；此前独立测试后端端口绑定被环境拒绝。
- 未执行 Android/iOS 安装、真机麦克风/眼镜唤醒或真实声纹模型验收。

## 旧版证据路径

- 记忆：`samesoul_flutter/lib/core/api/privacy_memory_api.dart`、`features/profile/memory_page.dart`、`features/profile/profile_settings.dart`；架构以根目录 `AGENTS.md` 与 `deepseekback/docs/memory/MEMORY_OS.md` 的落地边界为准。
- 唤醒：`samesoul_flutter/lib/core/glasses/glasses_wake_listener.dart`、`glasses_chat_service.dart`、`glasses_bridge.dart`。
- 声纹：`samesoul_flutter/lib/core/api/speaker_recognition_api.dart`、`features/voice/speaker_profiles_page.dart`；Java 的 `com/samesoul/voice/SpeakerProfileController.java` 与 `SpeakerRecognitionService.java`。
- 相册：`samesoul_flutter/lib/core/api/photo_album_api.dart`、`features/gallery/memory_album_page.dart`。
- 录音：`samesoul_flutter/lib/core/api/voice_journal_api.dart`、`features/voice_journal/voice_journal_recorder.dart`；ASR 契约见 `core/api/glasses_api.dart`。
