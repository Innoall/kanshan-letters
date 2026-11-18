# iPhone 开发环境联调

这份配置只用于开发者的 iPhone 在同一 Wi-Fi 下访问 Mac 临时代理，不是正式发布的账号或生产认证方案。

截至 2026-11-18，此前真实 AI 聊天及官方搜索写信已通过“模拟器 → 本地服务端 → 官方 API”完成联调。新增真实 API 诊断返回 HTTP 429 / `insufficient_quota`，被上游拒绝，没有模型回复。工作台显示 35,600 积分，同名开放平台账号的体验余额、充值余额均为 0；当前 API entitlement 未能使用工作台积分，共享方式仍待确认，不能断言用户全部额度耗尽。详见 [AI_CONNECTION_ISSUE.md](AI_CONNECTION_ISSUE.md)。

最新 **0.1.1（build 2）已签名、安装并在真实 iPhone 启动**。用户已完成开发者信任，并在新版聊天页检查连接后确认显示“AI额度暂不可用”；**iPhone → Mac 代理的实际连接、鉴权及模型错误展示已验证**。当前阻塞为官方 API 的模型授权或额度，非已知的网络或客户端配置故障。

Mac 本地代理健康检查曾返回 HTTP 200，模型配置和访问认证均已启用。0.1.1 的 `GET /v1/connection` 检查代理可达、鉴权，并返回模型是否已配置，不消耗模型或搜索额度。它不验证上游实际生成权益；成功的代理检查不会清除仍存在的模型额度错误。当前连接状态不再读取历史离线气泡；旧消息的离线标记仅描述那一次回复。

## 免费开发签名期限

本次 profile 有效至 **2026-11-25 02:34（香港时间）**，设备注册和应用标识均已核对。免费 Personal Team 配置通常约 7 天到期，届时需重新连接 Mac，在同一工程下构建、签名并安装；准确有效期以实际 profile 为准。依据：[Apple 个人团队说明](https://developer.apple.com/help/account/basics/about-your-developer-account)。

本机已签名的产物：`/Users/niubili/Library/Developer/Xcode/DerivedData/KanshanPhone/Build/Products/Debug-iphoneos/Kanshan.app`。

## App 的开发连接

Debug 构建可以通过环境变量 `KANSHAN_API_BASE_URL` 或 Info.plist 的 `KanshanAPIBaseURL` 指定临时后端。

- HTTPS 地址照常允许。
- localhost / 127.0.0.1 / ::1 的 HTTP 保持原有模拟器行为，不要求开发令牌。
- 物理 iPhone 访问 Mac 时，Debug 额外允许带开发令牌的 RFC1918 私有 IPv4 地址（10.x、172.16–31.x、192.168.x）或 `.local` 主机名。
- 开发令牌从 `KANSHAN_DEVELOPMENT_TOKEN` 或 `KanshanDevelopmentToken` 读取，随请求作为 `Authorization: Bearer ...` 发送。它只用于临时代理授权，**不是模型 API Key，也不是知乎 Access Secret**。
- 空值、未展开的 Xcode 占位符和包含换行的令牌不会被用于请求；无令牌的局域网 HTTP 连接退回离线陪伴。

私密地址和代理令牌由不入库的本地 xcconfig 注入 **Debug 配置**，不在这份文档记录具体地址或令牌。主工程也需提供对应的本地网络权限说明与仅限调试的网络配置。iPhone 首次访问本地网络时，由用户确认系统权限。Mac 与 iPhone 需保持在可互相访问的同一 Wi-Fi，Mac 临时服务需要保持运行。

## Release 的边界

Release 编译分支不读取环境变量或 Info.plist 中的开发令牌，也不保留或发送构造函数传入的共享开发令牌；不会放行局域网 HTTP 地址。Release 构建配置本身也不得引用私密 Debug xcconfig 或将共享令牌写进安装包。

正式发行仍需 HTTPS 云端服务、真正的用户登录会话和按用户配额。共享代理令牌不能替代生产用户会话。模型凭证与知乎凭证始终只留在服务端私密配置中。

## 验证方式

当前 **19 项 Swift 测试在 Debug / Release 均通过，22 项 Node mock 测试通过**；Debug / Release 的设备及模拟器构建均通过。其中 `Tests/CompanionTransportTests.swift` 使用注入的 URLSession 与 URLProtocol 拦截请求，检查 Debug 的 Bearer 传输、无令牌 localhost 行为、Release 忽略开发令牌、局域网地址策略和独立连接检查；不访问真实主机、不读取真实 `.env` 或本地私密 xcconfig、不消耗 API 额度。

0.1.1 已在物理 iPhone 运行，开发者信任、代理连通和错误展示已验证。当前 `zhida-fast-1p5` 请求返回 HTTP 429 / `insufficient_quota`，同一官方 endpoint 下的 `zh-hackathon-model-1` 请求返回 HTTP 400 / `model_not_found`，均未生成回复。下一步应请赛事技术方确认工作台积分共享方式，以及所需 tenant、endpoint 和授权步骤；本轮文档更新没有新增请求。