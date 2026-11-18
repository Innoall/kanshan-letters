# 看山来信 · 服务端接入适配器

这是第一版 iPhone App 的模型与知乎素材接口。仅使用 Node 内置模块，没有第三方 npm 依赖。源码与提交内容不包含真实模型密钥、知乎凭证或 OAuth 应用凭证；开发者的私密配置仅留在服务端 `.env`，尚未向外部署服务。

## 本地运行

需要 Node **22.9 或更新版本**。自动化验证使用 Node 24.22.3。

```sh
cd server
cp .env.example .env
npm start
```

默认监听 `127.0.0.1:8787`。不填写模型凭证也能启动；`GET /health` 会返回配置状态，模型请求会返回 `503 MODEL_NOT_CONFIGURED`，iPhone 客户端保留明确的离线陪伴体验。复制的 `.env` 已被本目录 `.gitignore` 排除。

```sh
curl http://127.0.0.1:8787/health
npm test
```

## 选择模型提供方

默认 `AI_PROVIDER=openai-compatible`，保留现有 OpenAI 兼容服务接入：`AI_BASE_URL` 填官方提供的 API 根地址，例如以 `/v1` 结尾的地址；适配器在其后追加 `chat/completions`，另配置 `AI_MODEL`、`AI_API_KEY`。

也可以显式选择知乎官方直答：

```text
AI_PROVIDER=zhihu
ZHIHU_ACCESS_SECRET=<服务端配置的知乎开放平台凭证>
ZHIHU_MODEL=zhida-fast-1p5
```

知乎 provider 固定调用 `POST https://developer.zhihu.com/v1/chat/completions`，使用 `Authorization: Bearer <ZHIHU_ACCESS_SECRET>` 与秒级 `X-Request-Timestamp`。请求正文只发送官方保证支持的 `model`、`messages`、`stream: false` 三个字段，不额外发送 temperature、max_tokens、response_format 等参数。默认模型 `zhida-fast-1p5`；可选支持 role/content 上下文的 `zhida-thinking-1p5`。没有对应 Access Secret 时仍返回503，不使用其他提供商的密钥代替。契约依据：[知乎官方直答文档](https://developer.zhihu.com/docs?key=zhida)。

当前已按用户授权采用知乎开放平台直答。2026-11-18 晚间复测，`zhida-fast-1p5` 的真实聊天和知乎检索写信均返回 HTTP 200、`isOffline=false`，模拟器 App 在线回复亦验证成功。用户确认 API 凭证／额度与工作台不通用；平台刷新后余额仍为 ¥0.00，尚不能确认付费到账或可持续额度。此前 `429 insufficient_quota` 与错误模型名的拒绝记录保留在 [连接核对记录](../docs/AI_CONNECTION_ISSUE.md)和[联调记录](../docs/MODEL_INTEGRATION.md)。凭证仅在服务端，不读取工作台 Cookie、内部 Token 或未公开接口。

## 接口

- `GET /health`：仅返回版本、模型是否配置、素材数量、知乎搜索是否配置、OAuth 准备状态、是否要求访问授权。没有提供商地址、模型名称或任何凭证。
- `GET /v1/capabilities`：同样的能力状态；配置 `APP_API_TOKEN` 后此入口要求授权。
- `GET /v1/connection`：走同样鉴权，返回 `{ "status": "ok", "modelConfigured": true/false }`，检查代理可达与配置状态；不调用模型或搜索、不消耗其额度，不验证上游生成权益。
- `POST /v1/chat`：`{ "messages": [{ "speaker": "user", "text": "今天有点紧张" }], "displayName": "小林" }`。兼容 iPhone 当前发送的 `{ "role": "user", "content": "..." }` 形式。只接受用户与看山角色，不接受客户端的 system 消息。最多24条、每条500字。
- `POST /v1/letters`：`{ "destinationID": "reality", "question": "面试前有点紧张", "displayName": "小林" }`。
- `/auth/zhihu/*`：返回 `501 OAUTH_NOT_READY`。没有虚构的登录成功页或未经验证的回调实现。

聊天返回 `text`、可选 `suggestedDestinationID` / `travelQuestion` / `sourceURL` 和 `isOffline: false`。信件返回 `text`、素材中的 `sourceTitle` / `sourceURL` / `sourceExcerpt` 和 `isOffline: false`。`sourceExcerpt` 直接取自真实 grounding 摘要，限160个用户可见字符，不接受模型自行生成的摘要。聊天限50字、信件限120字；超限优先回退到较靠后的完整句末，无合适句末则在上限内添加省略号，组合 emoji 不会被拆开。不从模型返回值接收来源 URL。

0.1.1 将当前连接检查与历史离线消息分开。上游余额/额度错误映射为 `MODEL_QUOTA_EXHAUSTED`（或资料服务的 `UPSTREAM_QUOTA_EXHAUSTED`），与普通速率限制区分；代理检查成功不清除模型额度错误。

目的地 ID：`reality`、`rhythm`、`emotion`、`explore`、`dali`、`kamakura`、`mohe`、`swiss`。

## 真实内容与出处

`content.json` 当前是空数组，没有把测试资料或占位链接混入用户内容。配置真实内容有两种方式：

1. 在 `content.json` 中录入已审核的真实知乎回答或文章摘要。每条包含 `title`、`sourceURL`、`excerpt`、`destinationIDs`，可附 `keywords`。`sourceURL` 必须为 HTTPS 知乎问题/回答/文章页面，`excerpt` 必须确实来自该原文，`destinationIDs` 使用上方 ID。开发者负责核实来源及使用授权。
2. 配置 `ZHIHU_ACCESS_SECRET`（兼容别名 `ZH_ACCESS_SECRET`），调用知乎官方站内搜索。契约核对自仓库 `resources/integration-reference/http-api.md`：`GET https://developer.zhihu.com/api/v1/content/zhihu_search`，参数 `Query`、`Count=3`；请求头 `Authorization: Bearer ...`、`X-Request-Timestamp`（秒级）、`Content-Type: application/json`；读取 `Code=0` 与 `Data.Items` 中的 `ContentText`、`Title`、`Url`。

优先使用匹配的已审核素材，否则尝试官方搜索。只将选定的一条素材交给模型，来源链接由服务端附上。没有知识出处的问题会回答“还没打听清楚”并加入旅行计划；缺少来源的旅行信返回 `503 KNOWLEDGE_NOT_AVAILABLE`，由 App 显示原创想象小信。普通寒暄与情绪倾诉跳过内容检索，直接进入受限的陪伴对话，不使用虚构的知识或真人故事。只有知识提问，以及面试、租房、睡眠等具体知识话题才会尝试检索；缺少来源时仍只记入旅行计划，不调用模型编造事实。模型提示词要求只依据素材陈述知识，仍需在真实模型联调时检查内容质量。

## 访问控制与部署边界

- 默认只监听本机。`HOST` 设为 `0.0.0.0` 或其他非本机地址时，必须提供至少32字符的 `APP_API_TOKEN`，否则启动失败。
- 配置令牌后，请求使用 `Authorization: Bearer <APP_API_TOKEN>`；只有 `/health` 无需授权。令牌以常量时间比较。
- 这个令牌用于受控开发或服务间接入，**不应硬编码到对公众发行的 iPhone 安装包**。正式公开服务还需接入已验证的用户会话与用户配额，并通过 HTTPS 反向代理访问；当前版本尚未完成这一步，不要直接向公众开放开发代理。
- 请求体默认32 KiB；每 IP 每分钟默认30次业务请求；整体请求默认25秒，模型和搜索共用取消信号；上游响应最多1 MiB。不转发上游错误正文，不记录用户聊天或密钥。
- 未设置跨域白名单，也没有 `Access-Control-Allow-Origin: *`。接口主要供原生 App 或受控服务调用。
- OAuth 尚缺实际 App ID、App Key、HTTPS 回调登记及可靠 `state` 回传确认。在完成真实联调之前，不把知乎授权标记为可用。

## 验证

`npm test` 使用 `node:test` 和注入的模拟上游，不调用真实模型、不消耗真实额度。覆盖输入验证、未配置、鉴权、上游失败、字数限制、官方搜索协议、来源校验、无出处处理、超时、大小限制及速率限制。官方直答 provider 另验证固定 endpoint、Bearer 凭证、秒级时间戳、仅3个正文字段、模型档位、密钥隔离，以及忽略模型编造的来源和 reasoning_content。另验证寒暄/情绪陪伴不会消耗搜索调用，真正知识请求仍保持官方3字段正文。另验证超长中文的完整句收尾、组合emoji边界、信件正文提示词与真实素材摘要字段。当前共22项 mock 测试，另覆盖连接检查、鉴权、额度与限流错误区分及错误信息边界；Swift 的19项测试在 Debug / Release 均通过。
