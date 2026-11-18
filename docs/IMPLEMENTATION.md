# 看山来信 · 第一版开发约定

目标：原生 iPhone App，iOS 17+，SwiftUI。视觉与交互以 Figma 最终页 v12 为准，产品 PDF 补充规则。先交付可构建、可运行、可持久化的版本。

## 分工与文件边界
- 主代理：Xcode工程、App入口、DesignSystem.swift、HomeView.swift、RoomScene.swift、角色动画、整合与验证。
- 素材代理：scripts/prepare_assets.py、KanshanApp/Resources/Art/、KanshanApp/Resources/Animations/ 与素材清单，不改Swift。
- 领域代理：Models.swift、AppStore.swift、CompanionService.swift，以及相关Swift测试，不改UI。
- 页面代理：JourneyView.swift、MailboxView.swift、WardrobeView.swift、ShopView.swift、CalendarView.swift、ChatView.swift、OnboardingView.swift、SettingsView.swift，不改共享模型。

## 共享UI契约
所有页面使用 @EnvironmentObject var store: AppStore。主入口的 sheet/item 由 root管理，子页面可自行 NavigationStack。设计系统提供 KColor.ink/muted/blue/cream/paper/line，KCard、KButton、KIconButton、SectionHeading。图片均用 Image(art.rawValue) 或 Image(Art.xxx.rawValue)，Art枚举由主代理最终定义，暂先用Image("art_name")。

## 开发原则
不把演示内容冒充真实用户消息或真实AI输出。缺少外部API时保留清晰的离线陪伴体验，并用protocol/HTTP适配接入。真实知乎登录与模型调用待凭证联调。天气无API时使用“窗外晴/雪”的场景状态，不虚构实况。健康数据与屏幕时长单独处理。金币（雪花）、库存、签到、旅程、信件状态需要保存且不可重复领取。
