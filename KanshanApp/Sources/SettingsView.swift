import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var editingName = false
    @State private var name = ""
    @State private var healthInfo = false
    @State private var accountInfo = false
    @State private var confirmingDemoReset = false
    @State private var reminderGeneration = UUID()
    @AppStorage("arrivalRemindersEnabled") private var arrivalRemindersEnabled = false
    @State private var updatingReminders = false
    private var reminderToggle: Binding<Bool> {
        Binding(get: { arrivalRemindersEnabled }, set: { setArrivalReminders($0) })
    }
    private var lighting: Binding<String> {
        Binding(get: { store.forceNight.map { $0 ? "night" : "day" } ?? "auto" }, set: { store.forceNight = $0 == "auto" ? nil : $0 == "night" })
    }
    var body: some View {
        FeatureScreen(title: "小屋设置") {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 18) {
                        Image("app_icon").resizable().scaledToFit().frame(width: 66, height: 66).clipShape(RoundedRectangle(cornerRadius: 18))
                        VStack(alignment: .leading, spacing: 7) {
                            Text("\(store.displayName)的小屋").font(.system(size: 23, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                            Text("认识看山的第 \(daysTogether) 天").font(.system(size: 12)).foregroundStyle(KColor.muted)
                        }
                        Spacer()
                    }.padding(.top, 5)
                    PaperPanel {
                        VStack(spacing: 18) {
                            settingRow("看山怎么叫你", symbol: "person.crop.circle", value: store.displayName) { name = store.displayName; editingName = true }
                            Divider().overlay(KColor.line)
                            settingRow("知乎账号", symbol: "person.crop.circle.badge.checkmark", value: "尚未连接") { accountInfo = true }
                        }
                    }
                    VStack(alignment: .leading, spacing: 11) {
                        Text("小屋的感觉").font(.system(size: 17, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                        PaperPanel {
                            VStack(alignment: .leading, spacing: 21) {
                                HStack { Label("窗外的时间", systemImage: "sun.max").font(.system(size: 14)).foregroundStyle(KColor.ink); Spacer() }
                                Picker("窗外的时间", selection: lighting) {
                                    Text("随时间").tag("auto")
                                    Text("白天").tag("day")
                                    Text("夜晚").tag("night")
                                }.pickerStyle(.segmented)
                                Text("跟随真实时间时，小屋会在夜里亮起灯。")
                                    .font(.system(size: 11)).foregroundStyle(KColor.muted)
                                Divider().overlay(KColor.line)
                                Toggle(isOn: $store.hapticsEnabled) {
                                    Label("轻轻的触感反馈", systemImage: "hand.tap").font(.system(size: 14)).foregroundStyle(KColor.ink)
                                }.tint(KColor.blue)
                                Toggle(isOn: $store.soundEnabled) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Label("小屋音乐与互动音效", systemImage: "speaker.wave.1").font(.system(size: 14)).foregroundStyle(KColor.ink)
                                        Text("轻轻的配乐，以及拆信、聊天、旅行的小声音。")
                                            .font(.system(size: 11)).foregroundStyle(KColor.muted)
                                    }
                                }.tint(KColor.blue)
                                Divider().overlay(KColor.line)
                                Toggle(isOn: reminderToggle) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Label("旅行归来提醒", systemImage: "bell").font(.system(size: 14)).foregroundStyle(KColor.ink)
                                        Text(updatingReminders ? "正在确认通知许可…" : "旅行到时间时，在锁屏上轻轻提醒你。")
                                            .font(.system(size: 11)).foregroundStyle(KColor.muted)
                                    }
                                }.tint(KColor.blue).disabled(updatingReminders)
                                    .accessibilityIdentifier("settings-arrival-reminders")
                            }
                        }
                    }
                    PaperPanel {
                        VStack(alignment: .leading, spacing: 13) {
                            HStack {
                                Image(systemName: "heart").font(.system(size: 23, weight: .light)).foregroundStyle(KColor.blue)
                                Text("让看山更懂你的日常").font(.system(size: 15, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                            }
                            Text("步数、睡眠等数据只会在你同意后读取。现在也可以直接告诉看山，今天过得怎么样。")
                                .font(.system(size: 12)).foregroundStyle(KColor.muted).lineSpacing(6)
                            Button("关于健康数据") { healthInfo = true }.font(.system(size: 12)).foregroundStyle(KColor.ink)
                        }
                    }
                    PaperPanel(tint: store.companionNeedsAttention ? KColor.cream : .white) {
                        VStack(alignment: .leading, spacing: 15) {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: store.companionNeedsAttention ? "cloud" : "sparkles")
                                    .font(.system(size: 20, weight: .light)).foregroundStyle(KColor.blue).padding(.top, 1)
                                VStack(alignment: .leading, spacing: 7) {
                                    Text(store.companionStatusText).font(.system(size: 15, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                                    Text(store.companionStatusDetail).font(.system(size: 11)).foregroundStyle(KColor.muted).lineSpacing(5)
                                }
                            }
                            Button {
                                Task { await store.checkCompanionConnection() }
                            } label: {
                                HStack(spacing: 7) {
                                    if store.isCheckingCompanionConnection { ProgressView().controlSize(.mini) }
                                    else { Image(systemName: "arrow.clockwise").font(.system(size: 11)) }
                                    Text(store.isCheckingCompanionConnection ? "正在检查连接…" : "检查连接").font(.system(size: 12, weight: .medium))
                                }.foregroundStyle(KColor.ink).padding(.horizontal, 13).padding(.vertical, 10)
                                    .background(KColor.blue.opacity(0.15), in: Capsule())
                            }.buttonStyle(.plain).disabled(store.isCheckingCompanionConnection)
                                .accessibilityIdentifier("settings-check-connection")
                        }
                    }
                    PaperPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("演示与重新开始").font(.system(size: 15, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                            Text("清空本机进度，重新认识看山、看功能介绍并设置名字。")
                                .font(.system(size: 12)).foregroundStyle(KColor.muted).lineSpacing(5)
                            Button {
                                confirmingDemoReset = true
                            } label: {
                                Label("重置演示", systemImage: "arrow.counterclockwise")
                                    .font(.system(size: 13, weight: .medium)).foregroundStyle(KColor.ink)
                                    .padding(.horizontal, 15).padding(.vertical, 11)
                                    .background(KColor.blue.opacity(0.15), in: Capsule())
                            }.buttonStyle(.plain).accessibilityIdentifier("settings-reset-demo")
                        }
                    }
                    VStack(spacing: 8) {
                        Text("看山来信").font(.system(size: 18, design: .serif)).foregroundStyle(KColor.ink)
                        Text("把日子，过成值得写信的小事。")
                            .font(.system(size: 11, design: .serif)).foregroundStyle(KColor.muted)
                        Text("VERSION \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.4") · FIRST LETTER").font(.system(size: 8, weight: .medium)).tracking(2).foregroundStyle(KColor.muted.opacity(0.6)).padding(.top, 6)
                    }.frame(maxWidth: .infinity).padding(.vertical, 17)
                }.padding(23).padding(.bottom, 12)
            }
            .task {
                await ArrivalNotifications.shared.refreshAuthorization()
                await store.checkCompanionConnection()
            }
            .alert("看山该怎么叫你？", isPresented: $editingName) {
                TextField("你的名字", text: $name)
                Button("记住啦") { store.updateName(String(name.prefix(12))) }
                Button("先不改", role: .cancel) { }
            }
            .alert("健康数据", isPresented: $healthInfo) { Button("知道了", role: .cancel) { } } message: {
                Text("这个版本暂未读取你的健康记录。健康连接开放后，会由 iPhone 分别询问步数和睡眠的读取许可；你随时可以拒绝或关闭。")
            }
            .alert("知乎账号", isPresented: $accountInfo) { Button("先在小屋里玩", role: .cancel) { } } message: {
                Text("知乎登录暂不可用。现在的小屋、信件和收藏保存在这台 iPhone 上，可以继续安心体验。")
            }
            .alert("重新开始演示？", isPresented: $confirmingDemoReset) {
                Button("先不重置", role: .cancel) { }
                Button("清空并重新开始", role: .destructive) { resetDemo() }
                    .accessibilityIdentifier("settings-confirm-reset-demo")
            } message: {
                Text("这会清空这台 iPhone 上的名字、聊天、信件、旅行、签到和任务记录，将雪花、库存与小屋设置恢复初始状态，并关闭归来提醒。随后回到欢迎介绍和起名流程，清空后无法撤销。")
            }
        }
    }
    private func resetDemo() {
        reminderGeneration = UUID()
        ArrivalNotifications.shared.resetForDemo()
        arrivalRemindersEnabled = false
        SoundPlayer.shared.resetForDemo()
        store.resetForDemo()
    }
    private func setArrivalReminders(_ enabled: Bool) {
        guard !updatingReminders else { return }
        updatingReminders = true
        let generation = reminderGeneration
        Task { @MainActor in
            defer { if generation == reminderGeneration { updatingReminders = false } }
            do {
                let actual = try await ArrivalNotifications.shared.setEnabled(enabled)
                guard generation == reminderGeneration else { return }
                arrivalRemindersEnabled = actual
                if enabled && !actual {
                    store.showToast("还没有通知许可。可以在 iPhone 设置里允许看山提醒你。", symbol: "bell.slash")
                } else if actual {
                    if let journey = store.journey {
                        let name = journey.isSurprise ? "一次小旅行" : store.currentDestination?.name ?? "一次小旅行"
                        ArrivalNotifications.shared.schedule(journey: journey, destinationName: name)
                    }
                    store.showToast("开好啦，旅行到时间时会轻轻提醒你。", symbol: "bell")
                } else {
                    store.showToast("归来提醒已关闭，小屋还是随时等你。", symbol: "bell.slash")
                }
            } catch {
                guard generation == reminderGeneration else { return }
                arrivalRemindersEnabled = false
                store.showToast("这次没能打开提醒，稍后再试试吧。", symbol: "bell.slash")
            }
        }
    }
    private var daysTogether: Int { max(1, (Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: store.profile.joinedAt), to: Calendar.current.startOfDay(for: Date())).day ?? 0) + 1) }
    private func settingRow(_ title: String, symbol: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 17, weight: .light)).frame(width: 22)
                Text(title).font(.system(size: 13))
                Spacer()
                Text(value).font(.system(size: 12)).foregroundStyle(KColor.muted).lineLimit(1)
                Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(KColor.muted)
            }.foregroundStyle(KColor.ink)
        }.buttonStyle(.plain)
    }
}
