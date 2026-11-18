import SwiftUI

struct ChatView: View {
    var isCompact = false
    var onExpand: (() -> Void)? = nil
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var showDailyState = false
    @State private var showUnlockQuestion = false
    @FocusState private var inputFocused: Bool
    private let moods = ["有点焦虑", "今天还不错", "想听你说说"]
    private let accent = KColor.blue
    private let bubbleLine = Color(red: 0.85, green: 0.90, blue: 0.95)

    var body: some View {
        VStack(spacing: 0) {
            if !isCompact {
            header
            if store.companionNeedsAttention { connectionNotice }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 18) {
                        if store.messages.isEmpty {
                            companionBubble("\(store.displayName)，今天过得怎么样？\n想说说吗？")
                        }
                        ForEach(store.messages) { message in
                            VStack(alignment: message.speaker == .user ? .trailing : .leading, spacing: 8) {
                                messageRow(message)
                                if let referenceID = message.referenceDestinationID {
                                    CharacterReadingPanel(destinationID: referenceID).padding(.leading, 40)
                                }
                            }.id(message.id)
                        }
                        if store.isReplying {
                            HStack(alignment: .bottom, spacing: 10) {
                                KanshanAvatar(size: 30)
                                HStack(spacing: 9) {
                                    Text("看山正想一想").font(.system(size: 12)).foregroundStyle(KColor.muted)
                                    ProgressView().controlSize(.mini)
                                }.padding(14).background(.white, in: RoundedRectangle(cornerRadius: 18))
                                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(bubbleLine))
                                Spacer(minLength: 40)
                            }.id("replying")
                        }
                        if let destinationID = store.suggestedDestinationID,
                           let destination = store.destination(destinationID), store.journey == nil {
                            recommendation(destination)
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 18)
                }.scrollDismissesKeyboard(.interactively)
                    .onChange(of: store.messages.count) { _, _ in scrollToLatest(proxy) }
                    .onChange(of: store.isReplying) { _, _ in scrollToLatest(proxy) }
                    .onChange(of: store.suggestedDestinationID) { _, _ in scrollToLatest(proxy) }
                    .onChange(of: inputFocused) { _, focused in if focused { scrollToLatest(proxy) } }
                    .onAppear { scrollToLatest(proxy, animated: false) }
            }
            } else {
                Text("往上拉，可以和看山慢慢聊")
                    .font(.system(size: 11)).foregroundStyle(KColor.muted).padding(.top, 22).padding(.bottom, 6)
                Spacer(minLength: 0)
            }
            composer
        }
        .background(.white)
        .overlay(alignment: .top) {
            if let toast = store.toast {
                ToastView(toast: toast).padding(.top, 8).id(toast.id).onTapGesture { store.clearToast() }
            }
        }
        .task { await store.checkCompanionConnection() }
        .onChange(of: inputFocused) { _, focused in if focused { onExpand?() } }
        .sheet(isPresented: $showDailyState) {
            DailyStateView { text in showDailyState = false; submit(text) }
        }
        .sheet(isPresented: $showUnlockQuestion) { CommunityQuestionView().environmentObject(store) }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 13) {
            KanshanAvatar(size: 40)
            VStack(alignment: .leading, spacing: 4) {
                Text("看山").font(.system(size: 18, design: .serif)).foregroundStyle(KColor.ink)
                Text(store.journey == nil ? "在家 · \(store.companionStatusText)" : "旅行中 · 可以给它留言")
                    .font(.system(size: 11)).foregroundStyle(KColor.muted).lineLimit(2)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 7) {
                HStack(spacing: 8) {
                    Button { Task { await store.checkCompanionConnection() } } label: {
                        HStack(spacing: 4) {
                            if store.isCheckingCompanionConnection { ProgressView().controlSize(.mini) }
                            else { Image(systemName: "arrow.clockwise").font(.system(size: 10)) }
                            Text(store.isCheckingCompanionConnection ? "检查中" : "检查连接").font(.system(size: 10))
                        }.foregroundStyle(KColor.muted).padding(.vertical, 8)
                    }.buttonStyle(.plain).disabled(store.isCheckingCompanionConnection)
                        .accessibilityIdentifier("chat-check-connection")
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .medium))
                            .foregroundStyle(KColor.muted).frame(width: 28, height: 28)
                    }.accessibilityLabel("回到小屋")
                }
                if store.journey != nil {
                    Button("叫它回来") { store.recallJourney() }
                        .font(.system(size: 11)).foregroundStyle(accent)
                }
            }
        }.padding(.horizontal, 16).padding(.top, 22).padding(.bottom, 10)
    }

    private var connectionNotice: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "cloud").font(.system(size: 11)).padding(.top, 2)
            Text(store.companionStatusDetail).font(.system(size: 10)).lineSpacing(3)
            Spacer(minLength: 0)
        }.foregroundStyle(KColor.muted).padding(.horizontal, 12).padding(.vertical, 9)
            .background(KColor.cream.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 16).padding(.bottom, 12)
            .accessibilityIdentifier("chat-connection-notice")
    }

    private func messageRow(_ message: ChatMessage) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            if message.speaker == .user { Spacer(minLength: 46) }
            else { KanshanAvatar(size: 30) }
            VStack(alignment: message.speaker == .user ? .trailing : .leading, spacing: 5) {
                Text(message.text).font(.system(size: 14)).lineSpacing(6).foregroundStyle(KColor.ink)
                    .padding(.horizontal, 14).padding(.vertical, 11)
                    .background(message.speaker == .user ? Color(red: 0.79, green: 0.89, blue: 0.97) : .white,
                                in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(message.speaker == .user ? .clear : bubbleLine))
                    .textSelection(.enabled)
                if message.speaker == .kanshan && message.isOffline && !isOpeningGreeting(message) {
                    Text(message.isPreset == true ? "看山的小小回应" : "离线回应")
                        .font(.system(size: 9)).foregroundStyle(KColor.muted.opacity(0.85)).padding(.leading, 4)
                }
                if let source = message.sourceURL, let url = URL(string: source) {
                    Link(destination: url) {
                        Label("出处 · 知乎回答", systemImage: "arrow.up.right").font(.system(size: 10)).foregroundStyle(accent)
                    }
                }
            }
            if message.speaker == .kanshan { Spacer(minLength: 38) }
        }
    }

    private func companionBubble(_ text: String) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            KanshanAvatar(size: 30)
            Text(text).font(.system(size: 14)).lineSpacing(6).foregroundStyle(KColor.ink)
                .padding(.horizontal, 14).padding(.vertical, 11).background(.white, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(bubbleLine))
            Spacer(minLength: 38)
        }
    }

    private func recommendation(_ destination: Destination) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            KanshanAvatar(size: 30)
            VStack(alignment: .leading, spacing: 13) {
                Text("让我去\(destination.name)帮你打听，\n带一封信回来，可以吗？")
                    .font(.system(size: 14)).lineSpacing(6).foregroundStyle(KColor.ink)
                HStack(spacing: 9) {
                    Button {
                        if store.isDestinationUnlocked(destination.id) {
                            store.startJourney(destinationID: destination.id, question: store.pendingTravelQuestion ?? "")
                        } else { showUnlockQuestion = true }
                        inputFocused = false
                    } label: {
                        Text(store.isDestinationUnlocked(destination.id) ? "可以，去吧" : "去解锁")
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(.white)
                            .padding(.horizontal, 18).padding(.vertical, 10).background(accent, in: Capsule())
                    }.buttonStyle(.plain)
                    Button { store.suggestedDestinationID = nil } label: {
                        Text("先不去").font(.system(size: 14)).foregroundStyle(KColor.muted)
                            .padding(.horizontal, 17).padding(.vertical, 10).background(.white, in: Capsule())
                            .overlay(Capsule().stroke(bubbleLine))
                    }.buttonStyle(.plain)
                }
            }.padding(14).background(.white, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(bubbleLine))
            Spacer(minLength: 20)
        }
    }

    private var composer: some View {
        VStack(spacing: 12) {
            if store.journey == nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(moods, id: \.self) { mood in quickReply(mood) { submit(mood) } }
                        quickReply("今天的状态") { inputFocused = false; showDailyState = true }
                            .accessibilityIdentifier("chat-daily-state")
                    }.padding(.horizontal, 16)
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField(store.journey == nil ? "和看山说点什么…" : "留一句话，等它回家看…", text: $draft, axis: .vertical)
                    .lineLimit(1...4).font(.system(size: 14)).foregroundStyle(KColor.ink)
                    .padding(.leading, 17).padding(.vertical, 13)
                    .accessibilityIdentifier("chat-input").focused($inputFocused)
                    .onChange(of: draft) { _, value in if value.count > 500 { draft = String(value.prefix(500)) } }
                Button { submit(draft) } label: {
                    FigmaIcon(name: "send", size: 19, color: .white)
                        .frame(width: 40, height: 40).background(accent.opacity(canSend ? 1 : 0.65), in: Circle())
                }.buttonStyle(.plain).disabled(!canSend).padding(6)
                    .accessibilityLabel("发送").accessibilityIdentifier("chat-send")
            }.background(.white, in: Capsule()).overlay(Capsule().stroke(bubbleLine))
                .shadow(color: accent.opacity(0.08), radius: 16, y: 7).padding(.horizontal, 16)
        }.padding(.top, 10).padding(.bottom, 12).background(.white)
    }
    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.isReplying }
    private func quickReply(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(.system(size: 12)).foregroundStyle(KColor.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Color(red: 0.96, green: 0.98, blue: 1), in: Capsule())
                .overlay(Capsule().stroke(bubbleLine))
        }.buttonStyle(.plain)
    }
    private func isOpeningGreeting(_ message: ChatMessage) -> Bool {
        guard let index = store.messages.firstIndex(where: { $0.id == message.id }) else { return false }
        return !store.messages[..<index].contains { $0.speaker == .user }
    }
    private func submit(_ value: String) {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !store.isReplying else { return }
        onExpand?()
        draft = ""; inputFocused = false
        if store.journey != nil {
            store.leaveMessage(text); SoundPlayer.shared.play("send", enabled: store.soundEnabled)
        } else {
            Task { @MainActor in
                guard !store.isReplying else { return }
                SoundPlayer.shared.play("send", enabled: store.soundEnabled)
                await store.sendMessage(text)
            }
        }
    }
    private func scrollToLatest(_ proxy: ScrollViewProxy, animated: Bool = true) {
        Task { @MainActor in
            await Task.yield()
            if animated { withAnimation(.easeOut(duration: 0.28)) { proxy.scrollTo("bottom", anchor: .bottom) } }
            else { proxy.scrollTo("bottom", anchor: .bottom) }
        }
    }
}
private struct DailyStateView: View {
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    private let states: [(symbol: String, title: String, message: String)] = [
        ("moon.zzz", "昨晚没睡够", "昨晚只睡了4小时，今天有点累"),
        ("moon.stars", "最近总是熬夜", "最近连续两天凌晨1点后还没睡"),
        ("figure.walk", "今天没怎么走动", "今天快18点了，步数还不到200步"),
        ("sun.max", "今天走了好多路", "今天走了8000多步！"),
        ("cloud.rain", "外面下雨了", "外面下雨了"),
        ("thermometer.low", "今天降温了", "今天比昨天冷了6度"),
        ("briefcase", "面试前有点紧张", "后天要面试，有点焦虑和紧张"),
        ("heart", "想被陪一会儿", "今天有点难过和孤单")
    ]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    FeatureHeading(title: "今天，想让看山知道什么？", subtitle: "点一句告诉它，它会认真听。")
                    Text("下面是你主动分享的状态；小屋没有自动读取睡眠、步数或天气。")
                        .font(.system(size: 12)).foregroundStyle(KColor.muted).lineSpacing(5)
                    ForEach(states.indices, id: \.self) { index in
                        let state = states[index]
                        Button { onSelect(state.message) } label: {
                            HStack(spacing: 14) {
                                Image(systemName: state.symbol).font(.system(size: 22, weight: .light))
                                    .frame(width: 35).foregroundStyle(KColor.blue)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(state.title).font(.system(size: 15, weight: .medium)).foregroundStyle(KColor.ink)
                                    Text(state.message).font(.system(size: 12)).foregroundStyle(KColor.muted)
                                }
                                Spacer(minLength: 6)
                                Image(systemName: "arrow.up.right").font(.system(size: 12)).foregroundStyle(KColor.muted)
                            }.padding(17).frame(maxWidth: .infinity, alignment: .leading)
                                .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 20))
                                .overlay(RoundedRectangle(cornerRadius: 20).stroke(KColor.line))
                        }.buttonStyle(.plain).accessibilityIdentifier("daily-state-\(index)")
                    }
                }.padding(23)
            }.background(KColor.paper)
                .navigationTitle("告诉看山").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("收起") { dismiss() }.tint(KColor.muted) } }
        }.presentationDragIndicator(.visible)
    }
}
