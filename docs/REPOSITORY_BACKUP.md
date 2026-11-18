# GitHub 私有备份

仓库：<https://github.com/Innoall/kanshan-letters>。本次保存的是 0.1.4（build 5）的完整项目与素材快照。

## 已保存

- `KanshanApp/`、`Kanshan.xcodeproj/`、`Package.swift`、`Tests/`：iPhone 源码、Xcode 工程、App 内资源和核心测试。
- `server/`：知乎直答与搜索代理、测试、配置示例。
- `scripts/`：素材处理、工程生成、模拟器运行脚本。
- 根目录《看山来信》PDF、36帧走路 ZIP、32帧摸摸 ZIP：用户提供的原始方案与动画包。
- `resources/`：Figma 画板导出、原始图片、设计参考、补充需求 Word、原始音效及来源清单、公开 API 参考。
- `docs/`：实现、素材、真机、声音、UI 还原与 AI 联调记录。
- `output/` 中经过选择的 App 截图、演示视频、功能说明 PDF 和预览图。PDF 记录的是 0.1.1 时的功能，当前源码为 0.1.4。
- `scripts/build_feature_guide_v0_1_1.py` 与 `resources/feature-guide-reference/`：历史功能说明 PDF 的生成源码及七张必要插图，已将项目路径改为相对路径。

## 仅保存在原 Mac

`server/.env`、`Config/Development.local.xcconfig`、签名证书及描述文件、Xcode 个人状态、账号／认证页面截图、编译产物及临时中间文件不进入 Git 历史。原文件没有被删除，现有手机连接配置继续使用原文件。

私有仓库用于保存项目，素材权利仍以原始设计、用户提供内容及各音效来源的授权为准；没有额外授予公开发布或再分发权利。

## 在新 Mac 恢复

1. 登录获准访问仓库的 GitHub 账号并克隆仓库。
2. 安装 Xcode 与 iOS 模拟器，打开 `Kanshan.xcodeproj`。直接选择模拟器即可运行明确标记的离线体验，打包后的图像、动画与声音已包含，无需先重建素材。
3. 在 `server/` 将 `.env.example` 复制为 `.env`，设置 `AI_PROVIDER=zhihu` 和自己的 `ZHIHU_ACCESS_SECRET`；在线运行需要可用的 API 额度。使用 Node 22.9+ 执行 `node --env-file=.env server.mjs`。
4. 真机开发时，将 `Config/Development.local.xcconfig.example` 复制为 `Config/Development.local.xcconfig`，填入 Mac 局域网地址及与服务端一致的随机代理令牌。让手机与 Mac 同 Wi-Fi，并保持服务运行。具体配置见 [DEVELOPMENT_PHONE.md](DEVELOPMENT_PHONE.md)。
5. 在 Xcode 选择自己的签名团队后构建安装。Apple 账号、钥匙串证书、API 密钥和原手机进度不随 GitHub 仓库迁移。

素材需要重新处理时，Python 脚本使用 Pillow；UI 提取另需 pdfplumber、reportlab 及 macOS CoreGraphics。无需下载外部素材即可使用仓库内原始输入重建。详情见 [ASSETS.md](ASSETS.md)、[SOUNDS.md](SOUNDS.md) 和 [UI_REFINEMENT.md](UI_REFINEMENT.md)。
