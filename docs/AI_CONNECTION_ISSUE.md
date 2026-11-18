# AI 连接核对记录

2026-11-18，香港时间。

## 最新复测

2026-11-18 19:41—19:43（香港时间），用户在实名认证／充值流程后回复“已完成”，按既有授权进行了三次少量真实生成：

- 后端真实聊天 HTTP 200，返回关于旧车票与旅行回忆的回复，`isOffline=false`。
- 模拟器 0.1.4 的聊天页收到真实模型回复；存档中新消息 `isOffline=false`，没有预设标记，页面显示“服务已连接”。
- 文化探索小镇真实检索写信 HTTP 200，包含知乎原文题名、链接和真实摘要，`isOffline=false`。来源为《【走吧，去帕米尔】7：喀什古城迷宫街巷里，藏着南疆最温柔的慰藉》。
- 平台刷新后已不显示“未实名认证”，但充值余额和体验余额仍为 ¥0.00。本轮成功调用证明当时可以生成，不证明付款到账、余额数额或未来可用额度。
- 用户 iPhone 最初因锁屏拒绝远程启动；用户随后在手机上发送非预设测试句，确认“收到回复，显示服务已连接”。本轮真机在线聊天验证完成，没有重新安装或重置进度。

用户已核实开放平台 API Token／额度与看山工作台不通用。官方赛事提供的 CLI Skill 中，OAuth Token 用于授权用户基础信息及用户数据；未提供登录后将第三方模型调用扣到工作台积分的协议。知乎登录可独立接入，不能据此把工作台积分认定为当前直答 API 的可用额度。若希望按登录用户使用工作台积分，需要另行取得官方开放接口及计费授权说明。官方资料入口：[赛事 Skill 下载](https://developer-cdn.zhihu.com/zhihu-cli/releases/stable/skill/zhihu-cli-skill.zip)，其中 `references/hackathon-oauth.md` 与 `references/oauth.md`。

## 此前故障记录（保留历史）

- 0.1.1（build 2）已签名并更新到 iPhone，启动成功。用户确认同一 Wi-Fi、本地网络许可已开启，聊天页显示「AI 额度暂不可用」。
- 原来的聊天标题误用了历史消息的离线标记；新版已改为实际连接状态。`GET /v1/connection` 检查服务可达、代理授权与模型配置，不调用模型或搜索，也不证明上游生成可用。
- 当时正式直答入口 `POST https://developer.zhihu.com/v1/chat/completions`，模型 `zhida-fast-1p5`，返回 HTTP 429、`error.code=insufficient_quota`。当时的故障诊断没有生成模型回复。
- 工作台页面显示 35,600 积分；同名登录用户的开放平台个人中心显示体验余额、充值余额均为 ¥0。不能将此解释为工作台积分耗尽。
- 工作台界面可见的模型名 `zh-hackathon-model-1` 在上述开放平台入口返回 HTTP 400、`model_not_found`；没有以该名称替换正式配置。
- [赛事积分领取说明](https://pcnsiq9mmnww.feishu.cn/wiki/KLxLwLugqiSqWIk0ekjcDMQhn0c)写明为看山工作台积分。此前曾尝试确认共享方式；用户现已核实当前 API 与工作台不通用，未找到第三方 App 按登录用户扣工作台积分的正式接口。
- 当时 19 项 Swift 测试在 Debug 和 Release 均通过，22 项 Node mock 测试通过；模拟器与真机签名构建通过。当前自动化测试已增至 34 项 Swift、22 项 Node mock，本轮仅做真实接入验证，没有修改实现或重复运行测试。

## 历史反馈草稿（本轮恢复后未发送）

你好，我正在开发黑客松项目「看山来信」。我的看山工作台显示还有 35,600 积分，但同一知乎账号的开放平台体验余额和充值余额都显示 ¥0。

我使用开放平台 Access Secret 调用 `POST https://developer.zhihu.com/v1/chat/completions`、模型 `zhida-fast-1p5`，返回 `429 insufficient_quota`。工作台界面中的 `zh-hackathon-model-1` 在这个接口返回 `400 model_not_found`。

请帮忙确认：这笔赛事积分供外部 App 调用时，应使用哪个正式 API、模型名及凭证？是否需要额外关联租户、登记应用或开通权限？

账号 UID：我可按要求单独提供。请勿要求在群聊中发送完整 Access Secret。

---

以上文字仅已准备，未代用户发出。官方开放平台支持入口：[联系我们](https://developer.zhihu.com/contact)。
