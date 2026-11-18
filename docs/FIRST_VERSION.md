# 第一版交付记录

交付对象为原生 iPhone App 工程：`Kanshan.xcodeproj`，scheme `Kanshan`，Bundle ID `com.kanshan.letters`，最低 iOS 17。当前版本 **0.1.1（build 2）**，验证环境为 Xcode 16.4、iOS 18.6 模拟器及用户 iPhone。

## 已实现

- 分层冰屋场景、昼夜雪窗和炉火，家具触摸反馈；36 帧走路、32 帧摸摸及轻量原创交互声音、环境循环。
- 喂食、服饰购买与换装、雪花余额、签到、日常任务和日历。
- 聊天、旅行安排与归来、信件和知识卡片界面、信箱归档、衣柜、设置和首次引导。主要功能页面由顶层 `fullScreenCover` 展示。
- 本机保存进度，保留旅行、库存、奖励领取及签到状态；真实的旅程归来本地通知默认关闭，由用户主动开启并授予许可。
- 用户授权的官方知乎直答与搜索适配，本机服务端已配置个人平台凭证；额度不足或网络不可用时，客户端明确显示本机离线陪伴或原创故事状态。
- 0.1.1 修复当前连接状态被历史离线消息影响的问题。新的 `GET /v1/connection` 检查代理可达、鉴权与模型配置，不消耗模型或搜索额度，不保证上游生成成功。

## 验证记录

- Xcode 模拟器构建成功，应用已安装并在 iOS 18.6 模拟器运行；主流程页面及交互通过模拟器检查，视觉记录保存在本地 `output/screenshots/`。
- Swift 核心逻辑、连接状态与传输策略 **19 项测试在 Debug / Release 均通过**；Node 服务端 **22 项 mock 测试通过**。Debug / Release 的设备与模拟器构建均通过；自动化测试不调用真实模型或消耗账号额度。
- 此前真实调用链已验证：模拟器 App 经本地服务端完成官方直答聊天，以及官方搜索并依据真实出处生成知识信。新增诊断中 `zhida-fast-1p5` 返回 HTTP 429 / `insufficient_quota`，同一官方 endpoint 使用工作台模型名 `zh-hackathon-model-1` 返回 HTTP 400 / `model_not_found`，均无回复；正文收尾与摘要调整仍未完成成功生成的真实复测。详见 [MODEL_INTEGRATION.md](MODEL_INTEGRATION.md)。
- 最新 **0.1.1（build 2）已通过 Personal Team 签名，成功安装并在真实 iPhone 启动**。用户已完成开发者信任，在新版聊天页检查连接后确认显示“AI额度暂不可用”；真机 → Mac 代理连接、鉴权及模型额度错误展示已验证。成功的代理检查不会清除仍存在的模型额度错误。
- 本机代理 `/health` 返回 HTTP 200，`modelConfigured=true`、`authenticationRequired=true`。`GET /v1/connection` 验证代理可达、鉴权并报告模型配置状态；此检查不调用上游、不消耗模型或搜索额度，也不保证实际生成。
- 素材生成可重复，68 张透明动画帧及 61 个语义命名 imageset 已校验；asset catalog 经 `actool` 编译通过。
- 本地 WAV 的编码、时长、峰值和环境循环首尾已校验。真实设备的扬声器音量和长期运行表现仍需真机体验。

## 接入与表现边界

真实 AI 聊天和知乎检索写信此前已完成模拟器端到端联调。2026-11-18 新增真实诊断被上游以 HTTP 429 / `insufficient_quota` 拒绝，没有模型回复。工作台显示 35,600 积分，同名账号的开放平台体验余额和充值余额均为 0；当前 API entitlement 未能使用工作台积分，尚未找到外部 API 共享配置说明。不能将这次拒绝解释为用户所有平台额度都已用完。事实和可提交给赛事方的模板见 [AI_CONNECTION_ISSUE.md](AI_CONNECTION_ISSUE.md)。

0.1.1 用独立检查表示当前代理连接状态，历史离线消息只保留当次回复的性质。`GET /v1/connection` 不消耗模型或搜索额度；代理连接、鉴权和模型配置正常，也不代表上游生成权益可用。真机到代理的连接与错误展示已验证，模型生成仍被官方 API 授权或额度挡住。本机凭证只保存在服务端私密 `.env`，不随源码提交。接口细节见 [服务端说明](../server/README.md)。

知乎 OAuth、用户授权后的 HealthKit 读取、匿名真人匹配及传信没有完成。离线聊天和旅途原创小信有明确标识；天气采用小屋场景状态，未接入真实天气实况。服务端尚未完成云端部署和面向公众的用户会话接入。

Debug 的真机局域网代理连接已准备：私密地址与临时共享代理令牌由不入库的本地 xcconfig 注入，仅用于同一 Wi-Fi 下访问 Mac。令牌不等于知乎 Access Secret，模型凭证始终在服务端。Release 不读取、携带或发送开发令牌，不引用私密 Debug 配置，也不放行局域网 HTTP。传输策略经模拟测试验证；0.1.1 真机启动、iPhone → Mac 实际连接与上游错误展示也已验证。详见 [DEVELOPMENT_PHONE.md](DEVELOPMENT_PHONE.md)。

服饰可随角色整体变换；现有附件和穿衣角色是静态图，未提供衣物随走路或摸摸每一帧精确形变的素材。基础动作使用用户提供的完整角色序列帧。图像和声音的细节见 `docs/ASSETS.md`。

当前交付包含工程、可运行的模拟器版本，以及已签名、安装并在真实 iPhone 运行的 0.1.1（build 2）Debug 版本。开发者信任、真机连接和额度错误展示已确认；当前 AI 生成仍受官方 API 授权或额度限制，未进行 App Store 发布。

本机签名产物为 `/Users/niubili/Library/Developer/Xcode/DerivedData/KanshanPhone/Build/Products/Debug-iphoneos/Kanshan.app`。此次 profile 有效至 **2026-11-25 02:34（香港时间）**；免费 Personal Team 通常需要约每 7 天重新连接 Mac、构建签名并安装，确切期限以实际 profile 为准。见 [Apple 个人团队说明](https://developer.apple.com/help/account/basics/about-your-developer-account)。

## 重建

`scripts/run_simulator.sh` 会检查可用 iOS 17+ 运行时，优先重用项目专用 iPhone 15 Pro Max，再按需创建设备、构建、安装和启动。`--build-only` 不创建或启动设备。脚本仅为当前进程设置 `DEVELOPER_DIR`，不会修改系统 `xcode-select`；完整构建日志保存在 `.derivedData/kanshan-build.log`。

已有 `server/.env` 时，在服务端目录使用 Node 22.9+ 运行 `node --env-file=.env server.mjs`，再在项目根目录执行 `KANSHAN_API_BASE_URL=http://127.0.0.1:8787 bash scripts/run_simulator.sh`。启动时通过 `SIMCTL_CHILD_KANSHAN_API_BASE_URL` 将服务地址传给模拟器进程，并重新启动 App 使配置生效；脚本不读取 `.env`、创建密钥或调用模型。不配置服务地址也可独立运行离线体验。

资源分别由 `scripts/prepare_assets.py` 和 `scripts/generate_sounds.py` 生成；工程由 `scripts/generate_project.py` 生成。原始 Figma、PDF 和动画包保留，可继续核对或替换。模拟器脚本只进行语法和选择逻辑检查，没有为了验证脚本而打断当前正在进行的界面验收。
