# 看山来信

原生 iPhone App 第一版，SwiftUI + SpriteKit，支持 iOS 17 及更新版本。界面以用户提供的 Figma 最终页为基础，产品规则参考《看山来信》方案。

完整素材及项目已备份至 GitHub 私有仓库。保存范围与新电脑恢复步骤见 [仓库备份说明](docs/REPOSITORY_BACKUP.md)。

小屋采用分层场景，包含 36 帧走路与 32 帧摸摸、昼夜雪窗与炉火、可触摸家具、喂食和换装；已接入签到、商店、日历、聊天、旅行和信箱，本地保存进度。旅程归来本地通知默认关闭，可由用户主动开启。0.1.6 的小屋按原始素材的 36 帧和逐帧时长播放走路动作，穿戴的九件服饰各有同步的透明帧。

0.1.4（build 5）已无线更新到 iPhone：对照 Figma 最终画板恢复原稿矢量图标、熊脸头像、渐变光晕背景、底部聊天弹层、紧凑信箱列表和手绘信纸；小屋家具及角色按原画板坐标校准。穿衣改用原稿配套整身形象，衣柜与小屋共用相同画布，避免将商品展示图错误叠到身体上。详见 [UI 还原记录](docs/UI_REFINEMENT.md)。

## 运行

在 Mac 安装 Xcode 及 iOS 模拟器运行时后，打开 `Kanshan.xcodeproj`，选择 **Kanshan** scheme 和 iPhone 模拟器运行；也可执行：

```sh
bash scripts/run_simulator.sh
```

脚本会重用或创建专用 iPhone 15 Pro Max 模拟器，完成构建、安装并重启 App；`--build-only` 只构建，不启动模拟器。默认使用 `/Applications/Xcode.app`，也支持通过 `DEVELOPER_DIR` 指定其他安装位置，不修改系统 Xcode 选择。没有服务端配置也可运行明确标注的离线体验。

当前 **0.1.4（build 5）** 已用用户的 Personal Team 签名并无线安装到 iPhone；Xcode 16.4、iOS 18.6 模拟器构建运行通过。2026-11-18 晚间复测，真实聊天、知乎搜索写信和模拟器 App 在线回复均已成功。用户随后在 iPhone 发送非预设消息，确认收到回复且显示“服务已连接”，本轮真机 AI 聊天也已验证。

此次签名有效至 **2026-11-25 02:34（香港时间）**。免费 Personal Team 的设备配置通常约 7 天到期，之后需连接 Mac 重新构建、签名并安装；本次以实际 profile 的上述期限为准。见 [Apple 个人团队说明](https://developer.apple.com/help/account/basics/about-your-developer-account)。

## 重置演示

0.1.2（build 3）新增 **小屋设置 → 演示与重新开始 → 重置演示**，已通过无线连接更新安装到用户 iPhone。二次确认后清空本机昵称、聊天、信件、旅行、足迹、签到、每日任务和小本子回答，恢复初始 120 雪花、食物与服装库存；取消旅行提醒并停止声音，回到欢迎页、功能介绍和起名流程。系统通知授权与服务端私密连接配置不会被撤销。

重置前尚未返回的聊天、连接检查及写信结果会被忽略，防止旧内容写回新的演示存档。重置不可撤销；更新安装本身不会清空进度，需在 App 内主动确认。

## 联网能力

0.1.3（build 4）已无线更新安装到 iPhone：按补充文档导入 1 首 Pixabay 配乐和 8 条音效，其中陌生来信风铃仅保留素材，等待真实传信功能。打开 **设置 → 小屋音乐与互动音效** 可听配乐和拆信、收发消息、旅行、换装解锁、签到的反馈。新增 **聊天 → 今天的状态**，由用户主动分享睡眠、活动、天气或心情，并得到本机预设回应；面试与大理示例信优先使用预设内容，面试、大理、瑞士的四条知乎延伸阅读已在对应页面提供。具体边界见 [补充互动内容](docs/CONTENT_UPDATE.md) 和 [音效来源](docs/SOUNDS.md)。

本机已按用户授权配置知乎官方直答与搜索。2026-11-18 晚间，`zhida-fast-1p5` 的真实聊天和检索写信均返回 HTTP 200、`isOffline=false`；模拟器 App 也收到非预设的在线回复。用户已确认 API 凭证／额度与看山工作台不通用。平台刷新后仍显示充值余额及体验余额 ¥0.00，因此成功调用不能作为付费到账或持续可用额度的证明。此前的 `429 insufficient_quota` 记录保留在 [AI 连接核对记录](docs/AI_CONNECTION_ISSUE.md)。

0.1.1 的当前连接状态改用 `GET /v1/connection` 独立检查，不再由历史离线消息决定。检查只验证代理可达、鉴权和模型已配置，不消耗模型或搜索额度，也不保证上游能实际生成；失败的生成请求仍有明确离线标识。

已有本机 `server/.env` 配置时，用 Node 22.9+ 在一个终端启动服务：

```sh
cd server
node --env-file=.env server.mjs
```

然后在另一个终端的项目根目录运行：

```sh
KANSHAN_API_BASE_URL=http://127.0.0.1:8787 bash scripts/run_simulator.sh
```

脚本只传递服务地址并重新加载 App，不创建凭证或发送模型请求。知乎 OAuth、健康数据读取、匿名用户之间的真实传信尚未完成。联调详情见 [模型接入记录](docs/MODEL_INTEGRATION.md)，服务端启动及配置见 [server/README.md](server/README.md)。

Debug 使用同一 Wi-Fi 下的 iPhone → Mac 私密局域网代理，地址和临时代理令牌由不入库的本地 xcconfig 注入。真机到代理的连接与鉴权、上游额度错误展示已验证；本轮实际 AI 生成已通过后端及模拟器验证。手机仍需要 Mac 服务运行且局域网可达。代理令牌与知乎 Access Secret 分开；Release 不读取、携带或发送这个开发令牌，也不放行局域网 HTTP。详见 [iPhone 开发联调](docs/DEVELOPMENT_PHONE.md)。

## 开发与交付记录

- [第一版范围及验证](docs/FIRST_VERSION.md)：已验证内容、待接入项及真机边界。
- 当前自动化验证：**34 项 Swift 测试在 Debug / Release 均通过，22 项 Node mock 测试通过**。0.1.3 的 Debug 设备与模拟器构建通过。自动化测试不调用真实模型或消耗额度。
- [素材说明](docs/ASSETS.md)：图像来源、动画锚点、声音及静态服饰限制。
- `scripts/prepare_assets.py`、`scripts/generate_sounds.py`：重建美术资源和原创声音；美术脚本需要 Pillow，声音脚本仅使用标准库。
- `python3 scripts/generate_project.py`：在新增或移除 Swift 源文件后重建工程。
- 核心逻辑测试：`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift test`；服务端测试：在 `server/` 执行 `npm test`（Node 22.9+）。
